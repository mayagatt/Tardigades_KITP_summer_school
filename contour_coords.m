%% find contours and coordinates
clear all
close all

% load video
[video, path] = uigetfile('*.avi', 'Select processed video to get contour coordinates');
vid = VideoReader(video);

% get video length
len = vid.NumFrames;

%% get region of interest
sample = read(vid,round(len/2));
imshow(sample); axis equal;
set(gca, 'Color',' white');
[xp, yp] = ginput(4);

%% get boundaries
boundaries = [];
cents = [];
mean_cents = [];
mean_com = [];

tracked = input('Have the blobs already been tracked?');

if tracked==0
    for i=1:len
        frame = read(vid, i);
        frame_g = im2gray(frame);

        BW_filled = imfill(frame_g,"holes");
        boundaries = bwboundaries(BW_filled);

        for j = 1:length(boundaries)
            coords = boundaries{j};
            area = polyarea(coords(:,1), coords(:,2));

            if (5 < area) && (area < 20)
                p = polyshape(boundaries{j}, 'Simplify', false);
                [x, y] = centroid(p);

                cents = [cents; x y];
            end
        end

        valid_cents = inpolygon(cents(:,1), cents(:,2), xp, yp);
        cents = cents(valid_cents,:);

        mean_x = mean(cents(:,1));
        mean_y = mean(cents(:,2));

        mean_cents = [mean_cents; mean_x mean_y];
    end

elseif tracked==1
    [coords, path_coords] = uigetfile('*.csv', 'Select file with tracked blob coordinates');
    tracked_coords = readmatrix(coords);

    data_nan = isnan(tracked_coords);
    tracked_coords(data_nan(:,2),3:end) = nan;

    [zero_idx] = find(tracked_coords(:,6)==0);
    tracked_coords(zero_idx,3:end) = nan;

    [neg_idx] = find(tracked_coords(:,6)==-1);
    tracked_coords(zero_idx,3:end) = nan;

    filetype = input('0 for TT, 1 for DLT');
    % if filetype == 1
    %     num_cols = size(tracked_coords,2);
    %     num_blobs = num_cols/2;
    %
    %     for a=1:size(tracked_coords,2)
    %         X = find(tracked_coords(:,a));
    %         for b=5:size(tracked_coords(:,a),1)-5
    %             if isnan(tracked_coords(b,a))
    %                 if (sum(isnan(tracked_coords((b-4):(b-1),a))) <= 3) && (sum(isnan(tracked_coords((b+1):(b+4),a))) <= 3)
    %                     tracked_coords(b,a) = interp1([X(b-4:b-1,1); X(b+1:b+4,1)], [tracked_coords(X(b-4:b-1,1),a); tracked_coords(X(b+1:b+4,1),a)], X(b,1), 'makima');
    %                 end
    %             end
    %         end
    %     end
    %
    %     for i=1:length(tracked_coords)
    %
    %         x_coords = tracked_coords(i, 1:2:num_cols);
    %         y_coords = tracked_coords(i, 2:2:num_cols);
    %
    %         mean_x = mean(x_coords, 'omitnan');
    %         mean_y = mean(y_coords, 'omitnan');
    %
    %         mean_com = [mean_com; mean_x mean_y];
    %     end
    % end

    if filetype==0

        animal_ID = unique(tracked_coords(:,2));
        animal_ID(animal_ID==0) = nan;
        animal_ID = animal_ID(~isnan(animal_ID),1);
        % assume tracked_coords is N x M where:
        % col1 = frame, col2 = animal ID, cols6-7 = X,Y

        % get unique animal IDs (ignore ID==0)
   
        numFrames  = unique(tracked_coords(:,1));

        nF = numel(numFrames);
        nA = numel(animal_ID);

        all_frame_data = cell(nF, nA);     % preallocate

        for fi = 1:nF
            fnum = numFrames(fi);
            rows = (tracked_coords(:,1) == fnum);       % logical rows for this frame
            ids_in_frame = tracked_coords(rows, 2);     % animal IDs present
            coords_in_frame = tracked_coords(rows, 6:7);% corresponding XY

            for ai = 1:nA
                id = animal_ID(ai);
                loc = find(ids_in_frame == id, 1);  % index into ids_in_frame / coords_in_frame
                if isempty(loc)
                    all_frame_data{fi, ai} = [NaN, NaN];   % keep shape consistent
                else
                    all_frame_data{fi, ai} = coords_in_frame(loc, :);
                end
            end
        end
    
        XY = reshape(cell2mat(all_frame_data), nF, 2*nA);
        XY(XY==-1) = nan;
        num_cols = size(XY,2);

        for i=1:size(XY,1)

            x_coords = XY(i, 1:2:num_cols);
            y_coords = XY(i, 2:2:num_cols);

            mean_x = mean(x_coords, 'omitnan');
            mean_y = mean(y_coords, 'omitnan');

            mean_com = [mean_com; mean_x mean_y];
        end
    end

end


for a=1:size(mean_com,2)
    X = find(mean_com(:,a));
    for b=5:size(mean_com(:,a),1)-5
        if isnan(mean_com(b,a))
            if (sum(isnan(mean_com((b-4):(b-1),a))) <= 3) && (sum(isnan(mean_com((b+1):(b+4),a))) <= 3)
                mean_com(b,a) = interp1([X(b-4:b-1,1); X(b+1:b+4,1)], [mean_com(X(b-4:b-1,1),a); mean_com(X(b+1:b+4,1),a)], X(b,1), 'makima');
            end
        end
    end
end


%% filter with sav-golay
sgf_x = sgolayfilt(mean_com(:,1), 3, 30-1);
sgf_y = sgolayfilt(mean_com(:,2), 3, 30-1);

mean_com_filt = [sgf_x sgf_y];

%% plot arena and per-frame mean center of mass
xp = [xp; xp(1)];
yp = [yp; yp(1)];

x_min = min(xp);
x_max = max(xp);
y_mid = (max(yp) - min(yp)) / 2;
y_mid = y_mid + min(yp);
figure;
plot(xp,yp, 'k-'); hold on
axis equal;
plot(XY(:,1:2:num_cols), XY(:,2:2:num_cols), '*-');
hold on
% plot([x_min, x_max], [y_mid, y_mid], 'r--', 'Linewidth', 2); hold on
plot(mean_com(:,1), mean_com(:,2), 'bo');
hold on
plot(mean_com_filt(:,1), mean_com_filt(:,2), '-k', 'LineWidth', 2);
set(gca, 'YDir', 'reverse');


%%
% figure; axis square
% plot(xp,yp, 'k-'); hold on;
% set(gca, 'YDir', 'reverse');
%
% for i = 1:length(mean_com)
%     plot(tracked_coords(i,1:2:num_cols), tracked_coords(i,2:2:num_cols), 'b.');
%     hold on
%     plot(mean_com_filt(i,1), mean_com_filt(i,2), '-k', 'MarkerSize', 6);
%     drawnow
% end

%%
save([video(1:end-4), '_CoM_tracks'], "mean_com", "mean_com_filt", "XY", "xp", "yp");

%% heatmaps for tardigrade positions (clean, single-pass pipeline)

% ---------------- PARAMETERS ----------------
binSize       = 3;      % larger => coarser resolution
applySmoothing = true;  % true -> apply gaussian smoothing; false -> no smoothing
sigma         = 1.5;   % gaussian sigma in HEATMAP BINS (not arena units)
pct           = 99.5;     % percentile for top clipping (computed inside arena)
gamma         = 0.6;    % gamma correction for visual appearance (0.3..1.2)

% ---------------- GRID / SIZING ----------------
resX = ceil(max(xp) / binSize);
resY = ceil(max(yp) / binSize);

% ---------------- BUILD POOLED FREQMAP ----------------
coords = XY;                    % nFrames x (2 * nAnimals) expected
freqMap = zeros(resY, resX);    % rows = Y, cols = X

for col = 1:2:size(coords,2)
    xcol = coords(:, col);
    ycol = coords(:, col+1);
    for t = 1:length(xcol)
        x = xcol(t); y = ycol(t);
        if ~isnan(x) && ~isnan(y)
            xi = floor(x / binSize) + 1;
            yi = floor(y / binSize) + 1;
            if xi >= 1 && xi <= resX && yi >= 1 && yi <= resY
                freqMap(yi, xi) = freqMap(yi, xi) + 1;
            end
        end
    end
end

% ---------------- SMOOTH (single place) ----------------
sm = freqMap;   % working map (counts per bin)
if applySmoothing
    if exist('imgaussfilt','file') == 2
        sm = imgaussfilt(sm, sigma);    % Image Processing Toolbox
    else
        % fallback: gaussian kernel + conv2
        ksize = max(3, 2*ceil(3*sigma)+1);
        h = fspecial('gaussian', ksize, sigma);
        sm = conv2(sm, h, 'same');
    end
end

% ---------------- BUILD BIN CENTER GRID & ARENA MASK ----------------
xCenters = ((1:resX) - 0.5) * binSize;     % 1 x resX
yCenters = ((1:resY) - 0.5) * binSize;     % 1 x resY
[Xc, Yc] = meshgrid(xCenters, yCenters);   % resY x resX

inArenaMask = inpolygon(Xc, Yc, xp, yp);   % logical mask

% ---------------- PERCENTILE CLIPPING (INSIDE ARENA) ----------------
insideVals = sm(inArenaMask);
if isempty(insideVals) || all(isnan(insideVals))
    topVal = max(sm(:));   % fallback
else
    topVal = prctile(insideVals(:), pct);
    if topVal == 0
        topVal = max(insideVals(:));    % fallback if percentile gives 0
    end
end

% ---------------- NORMALIZE, GAMMA-CORRECT, MASK OUTSIDE ----------------
smClamped = sm;
smClamped(smClamped > topVal) = topVal;    % clip highs
smNorm = smClamped / topVal;               % ~0..1 for inside arena
smGamma = smNorm .^ gamma;                 % gamma correction
smGamma(~inArenaMask) = NaN;               % outside -> transparent

% ---------------- PLOT (tight to arena, inferno unchanged) ----------------
figure('Color', [1 1 1]);   % white figure background
ax = axes;
hImg = imagesc(xCenters, yCenters, smGamma);
set(ax, 'YDir', 'reverse');    % top-left origin like images
axis(ax, 'equal');

% tight limits to arena extents
xlim([min(xp(:)) max(xp(:))]);
ylim([min(yp(:)) max(yp(:))]);

% transparency outside arena
hImg.AlphaData = ~isnan(smGamma);

% use inferno exactly as installed
colormap(inferno(256));
caxis([0 1]);   % 0 -> first color, 1 -> last color

% colorbar
cb = colorbar('EastOutside');
cb.Label.String = 'rel. occ.';

% arena outline on top
hold(ax, 'on');
if ~(xp(1) == xp(end) && yp(1) == yp(end))
    xp_plot = [xp(:); xp(1)];
    yp_plot = [yp(:); yp(1)];
else
    xp_plot = xp(:);
    yp_plot = yp(:);
end
hOutline = plot(ax, xp_plot, yp_plot, '-w', 'LineWidth', 1.5, 'Clipping', 'off');
uistack(hOutline, 'top');
hold(ax, 'off');
