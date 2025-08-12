% MotionBasedMOT.m
% A self-contained script for motion-based multi-object tracking
% on a static-background video of small, low-contrast animals.

%--------------------------- User Parameters ------------------------------
videoFile            = uigetfile('*.avi');    % Path to your video file
minBlobArea           = 100;             % Minimum area (in pixels) of detected blobs
fgNumGaussians        = 5;               % Number of Gaussians for background model
fgNumTrainingFrames   = 60;              % Frames used to train background
fgMinBackgroundRatio  = 0.9;             % Background ratio for detector
seOpenRadius          = 2;               % Radius for morphological open (disk)
seCloseRadius         = 5;               % Radius for morphological close (disk)
invisibleForTooLong   = 20;              % Frames until track is dropped
ageThreshold          = 8;               % Minimum age for track to be considered reliable
minVisibleCount       = 8;               % Minimum visible age to show a track
costOfNonAssignment   = 30;              % Cost for not assigning detection to a track

% Kalman filter parameters (constant-acceleration)
initialEstimateError  = [50, 50, 25, 25, 10, 10];
motionNoise           = [25, 10, 5];
measurementNoise      = 25;

%--------------------------- Initialization ------------------------------
reader = VideoReader(videoFile);
maskPlayer  = vision.VideoPlayer('Position', [740, 400, 700, 400]);
videoPlayer = vision.VideoPlayer('Position', [20, 400, 700, 400]);

detector = vision.ForegroundDetector( ...
    'NumGaussians',      fgNumGaussians, ...
    'NumTrainingFrames', fgNumTrainingFrames, ...
    'MinimumBackgroundRatio', fgMinBackgroundRatio);

blobAnalyser = vision.BlobAnalysis( ...
    'BoundingBoxOutputPort', true, ...
    'AreaOutputPort',        true, ...
    'CentroidOutputPort',    true, ...
    'MinimumBlobArea',       minBlobArea);

tracks = struct( ...                     % Initialize empty track array
    'id', {}, 'bbox', {}, 'kalmanFilter', {}, ...
    'age', {}, 'totalVisibleCount', {}, 'consecutiveInvisibleCount', {});
nextId = 1;                             % ID for the next new track

%--------------------------- Main Processing Loop ------------------------
while hasFrame(reader)
    frame = readFrame(reader);
    % 1) Detect moving objects
    mask = detector.step(frame);
    mask = imopen(mask,  strel('disk', seOpenRadius));
    mask = imclose(mask, strel('disk', seCloseRadius));
    mask = imfill(mask, 'holes');
    [areas, centroids, bboxes] = blobAnalyser.step(mask);

    % 2) Predict new locations of existing tracks
    for i = 1:length(tracks)
        predictedCentroid = predict(tracks(i).kalmanFilter);
        bbox = tracks(i).bbox;
        predictedCentroid = int32(predictedCentroid) - bbox(3:4)/2;
        tracks(i).bbox = [predictedCentroid, bbox(3:4)];
    end

    % 3) Assign detections to tracks
    nTracks     = length(tracks);
    nDetections = size(centroids, 1);
    cost = zeros(nTracks, nDetections);
    for i = 1:nTracks
        cost(i, :) = distance(tracks(i).kalmanFilter, centroids);
    end
    [assignments, unassignedTracks, unassignedDetections] = ...
        assignDetectionsToTracks(cost, costOfNonAssignment);

    % 4) Update assigned tracks
    for i = 1:size(assignments, 1)
        trackIdx     = assignments(i, 1);
        detectionIdx = assignments(i, 2);
        centroid     = centroids(detectionIdx, :);
        bbox         = bboxes(detectionIdx, :);
        correct(tracks(trackIdx).kalmanFilter, centroid);
        tracks(trackIdx).bbox               = bbox;
        tracks(trackIdx).age               = tracks(trackIdx).age + 1;
        tracks(trackIdx).totalVisibleCount = tracks(trackIdx).totalVisibleCount + 1;
        tracks(trackIdx).consecutiveInvisibleCount = 0;
    end

    % 5) Update unassigned tracks
    for idx = unassignedTracks'
        tracks(idx).age                   = tracks(idx).age + 1;
        tracks(idx).consecutiveInvisibleCount = tracks(idx).consecutiveInvisibleCount + 1;
    end

    % 6) Delete lost tracks
    if ~isempty(tracks)
        ages             = [tracks.age];
        totalVis         = [tracks.totalVisibleCount];
        visibility       = totalVis ./ ages;
        lostInds         = (ages < ageThreshold & visibility < 0.6) | ...
                            [tracks.consecutiveInvisibleCount] >= invisibleForTooLong;
        tracks(lostInds) = [];
    end

    % 7) Create new tracks for unmatched detections
    for i = unassignedDetections'
        centroid = centroids(i, :);
        bbox     = bboxes(i, :);
        kf = configureKalmanFilter( ...
            'MotionModel', 'ConstantAcceleration', ...
            'InitialLocation', centroid, ...
            'InitialEstimateError', initialEstimateError, ...
            'MotionNoise', motionNoise, ...
            'MeasurementNoise', measurementNoise);
        newTrack = struct( ...
            'id', nextId, 'bbox', bbox, 'kalmanFilter', kf, ...
            'age', 1, 'totalVisibleCount', 1, 'consecutiveInvisibleCount', 0);
        tracks(end+1) = newTrack;
        nextId = nextId + 1;
    end

    % 8) Display results
    frameOut = insertObjectAnnotation(im2uint8(frame), 'rectangle', ...
        cat(1, tracks.bbox), int32([tracks.id]'));
    maskOut  = insertObjectAnnotation(uint8(repmat(mask, [1 1 3])).*255, 'rectangle', ...
        cat(1, tracks.bbox), int32([tracks.id]'));
    maskPlayer.step(maskOut);
    videoPlayer.step(frameOut);
end

% Release system objects
release(maskPlayer);
release(videoPlayer);
release(detector);
release(blobAnalyser);
