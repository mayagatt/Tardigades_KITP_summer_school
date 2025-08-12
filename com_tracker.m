%% process videos for CoM tracking

clear all
close all

% load video
[video, path] = uigetfile('*.avi', 'Select video to analyze center of mass');
vid = VideoReader(video);

% get video length
len = vid.NumFrames;

% find median image (background) of video
% ! Do this because videos might have some jitter, etc., so the median
% background mask might help extract movement better
backgrounds = [];
n = 60;
idx = 1:n:len;

% extract every nth image to create the median
for i=1:length(idx)
    frame = read(vid, idx(i));
    frame_g = im2gray(frame);

    backgrounds(:,:,i) = frame_g;
end

% find median of all images
frame_med = median(backgrounds,3);
frame_med = uint8(frame_med);

% now subtract median from every nth frame you want to paste back into the
% video
n = 10;
idx = 1:n:len;
frames = [uint8(zeros(1080,1440,length(idx)))];

for i = 1:length(idx)
    frame = read(vid, idx(i));
    frame_g = im2gray(frame);
    % frame_g = imadjust(frame_g);

    % Smooth both current and background frames
    % frame_g_s = imfilter(frame_g, h, 'replicate');
    % frame_med_s = imfilter(frame_med, h, 'replicate');

    % Subtract background
    frame_sub = abs(frame_g - frame_med);
    frame_sub(frame_sub < 20) = 0; % simple threshold
    frame_sub = frame_sub * 4;     % enhance contrast

    % Binarize with bright foreground
    frame_bw = imbinarize(frame_sub, 'adaptive', 'ForegroundPolarity', 'bright');

    frames(:,:,i) = uint8(frame_bw) * 255; % scale to 0–255 for video
end


% let's create the video from the binarized frames
writerObj = VideoWriter([video,'_CoM.avi']);
writerObj.Quality = 100;

open(writerObj);

for u=1:length(idx)
    writeVideo(writerObj,uint8(frames(:,:,u)));
end
close(writerObj)