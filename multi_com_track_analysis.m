%% load multiple CoM tracks
[tracks, path] = uigetfile('*_tracks*.mat','MultiSelect','on');
if iscell(tracks)==0
    temp=tracks;clear tracks;
    tracks=cell(1,1);tracks{1}=temp;
end

all_mean_com = [];
all_mean_com_filt = [];
all_tracked_coords = [];

figure; axis equal;
hold on
set(gca, 'YDir', 'reverse');
xp = [xp; xp(1)];
yp = [yp; yp(1)];

x_min = min(xp);
x_max = max(xp);
y_mid = (max(yp) - min(yp)) / 2;
y_mid = y_mid + min(yp);
segments = linspace(min(yp), max(yp), 5);


plot(xp,yp, 'k-'); hold on

for i=1:length(tracks)
    load(tracks{i});

    all_mean_com = [all_mean_com; mean_com, repmat(i, length(mean_com),1)];
    all_mean_com_filt = [all_mean_com_filt; mean_com_filt, repmat(i, length(mean_com_filt),1)];
    all_tracked_coords{i} = XY;

    plot(mean_com(:,1), mean_com(:,2), 'LineWidth', 1);
    hold on
end
hold off

figure; axis equal;
hold on
set(gca, 'YDir', 'reverse');
xp = [xp; xp(1)];
yp = [yp; yp(1)];

x_min = min(xp);
x_max = max(xp);
y_mid = (max(yp) - min(yp)) / 2;
y_mid = y_mid + min(yp);
segments = linspace(min(yp), max(yp), 5);

plot(xp,yp, 'k-'); hold on


for i=1:length(tracks)
    load(tracks{i});

    plot(mean_com_filt(:,1), mean_com_filt(:,2), 'LineWidth', 1);
    hold on
end


%% plot mean of mean com
uni = unique(all_mean_com(:,3));

% Preallocate cell arrays to handle varying lengths
x_cells = cell(length(uni),1);
y_cells = cell(length(uni),1);
max_len = 0;

% First pass to determine max track length and collect data
for i = 1:length(uni)
    idx = find(all_mean_com(:,3) == uni(i));
    tracks_x = all_mean_com(idx,1);
    tracks_y = all_mean_com(idx,2);

    x_cells{i} = tracks_x(:);  % ensure column vector
    y_cells{i} = tracks_y(:);
    max_len = max(max_len, length(tracks_x));
end

% Initialize padded matrices
all_tracks_x = NaN(length(uni), max_len);
all_tracks_y = NaN(length(uni), max_len);

% Second pass to fill padded arrays
for i = 1:length(uni)
    len = length(x_cells{i});
    all_tracks_x(i,1:len) = x_cells{i};
    all_tracks_y(i,1:len) = y_cells{i};
end

mean_allTracks_x = mean(all_tracks_x, 'omitnan');
mean_allTracks_y = mean(all_tracks_y, 'omitnan');

%% filter with sav-golay
sgf_x = sgolayfilt(mean_allTracks_x(1,:)', 3, 30-1);
sgf_y = sgolayfilt(mean_allTracks_y(1,:)', 3, 30-1);

mean_com_filt = [sgf_x sgf_y];

%% mean of mean CoMs
plot(mean_com_filt(:,1), mean_com_filt(:,2), '-k', 'LineWidth', 2);


%%
outputname=[ "multiCoM_filt", '.mat'];
save(char(outputname), "mean_com", "mean_com_filt", "tracked_coords", "xp", "yp");

%% generating density heatmaps for positions of all tardigrades
% PARAMETERS
sigma   = 1;       % Gaussian smoothing
binSize = 3;       % larger = coarser resolution

resX = ceil(max(xp) / binSize);
resY = ceil(max(yp) / binSize);

Ntracks = numel(all_tracked_coords);
Nplots = Ntracks + 1;
nCols = ceil(sqrt(Nplots));
nRows = ceil(Nplots / nCols);

% INFERNO COLORMAP
try
    infernoMap = inferno(256);  % if cmocean or similar is installed
catch
    infernoMap = flipud(hot(256));  % crude fallback
end

figure('Renderer','painters');

% INITIALIZE pooled map
freqAll = zeros(resY, resX);

% --- INDIVIDUAL TRACKS ---
for k = 1:Ntracks
    coords = all_tracked_coords{k};  % [Nframes x 2*Nanimals]
    freqMap = zeros(resY, resX);

    for col = 1:2:size(coords,2)
        xcol = coords(:,col);
        ycol = coords(:,col+1);

        for t = 1:length(xcol)
            x = xcol(t); y = ycol(t);
            if ~isnan(x) && ~isnan(y)
                xi = floor(x / binSize) + 1;
                yi = floor(y / binSize) + 1;
                if xi >= 1 && xi <= resX && yi >= 1 && yi <= resY
                    freqMap(yi,xi) = freqMap(yi,xi) + 1;
                    freqAll(yi,xi) = freqAll(yi,xi) + 1;  % add to pooled map here!
                end
            end
        end
    end

    % Smooth & Normalize using robust clipping
    sm = imgaussfilt(freqMap, sigma);
    p98 = prctile(sm(:), 99);
    sm = min(sm, p98);
    sm = sm / p98;

    % PLOT
    ax = subplot(nRows, nCols, k);
    imagesc([1 resX]*binSize, [1 resY]*binSize, sm);
    colormap(ax, infernoMap);
    caxis([0 1]);
    axis(ax, 'xy');  % keep (0,0) at bottom-left
    set(ax, 'YDir', 'reverse');  % flip y-axis
    axis(ax, 'equal', 'tight');
    hold(ax, 'on');
    plot(ax, xp, yp, '-w', 'LineWidth', 1);
    title(ax, sprintf('Track %d', k));
    cb = colorbar(ax, 'EastOutside');
    cb.Label.String = 'rel. occ.';
end

% --- POOLED HEATMAP ---
smAll = imgaussfilt(freqAll, sigma);
p98 = prctile(smAll(:), 99);
smAll = min(smAll, p98);
smAll = smAll / p98;

axPool = subplot(nRows, nCols, Nplots);
imagesc([1 resX]*binSize, [1 resY]*binSize, smAll);
colormap(axPool, infernoMap);
caxis([0 1]);
axis(axPool, 'xy');
set(axPool, 'YDir', 'reverse');
axis(axPool, 'equal', 'tight');
hold(axPool, 'on');
plot(axPool, xp, yp, '-w', 'LineWidth', 1);
title(axPool, 'Pooled');
cb = colorbar(axPool, 'EastOutside');
cb.Label.String = 'rel. occ.';
