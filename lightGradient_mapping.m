%% mapping light gradient to arena
%
% IMPORTANT!!!
%
% Need to adjust max power value based on colour channel used (currently
% only mapped for Red and Blue channel), as well as
% relative strength of channel (e.g. 10 -> 255)
% ! Can use smoothed curve to estimate max power based on input used.

close all
clear all

%%
[video, path] = uigetfile('*.avi', 'Select raw video to get first frame');
vid = VideoReader(video);

% get video length
len = vid.NumFrames;

%% get region of interest
sample = read(vid,10000);
figure;
imshow(sample); axis equal;
set(gca, 'Color',' white');
[xp, yp] = ginput(4); % get LED region

% figure;
img_g = im2gray(sample);
% imshow(img_g);

%% get max of ROI
region = polyshape(xp,yp);

ROI_points = img_g(min(yp):max(yp),min(xp):max(xp));
max_intensity = max(max(ROI_points));

%% get power curves
% these are based off actual measurements of LED using photometer (from QBio 2025)
% red measurements
% example = [channel intensity, mW measured]
red_mW = [10 0.01;
    20 0.01;
    30 0.01;
    40 0.01;
    50 0.02;
    75 0.02;
    100 0.03;
    150 0.028;
    200 0.034;
    255 0.07];

% blue measurements
blue_mW = [10 0.003;
    20 0.004;
    30 0.005;
    40 0.006;
    50 0.007;
    75 0.020;
    100 0.026;
    150 0.056;
    200 0.091;
    255 0.110];

% green measurements
green_mW = [10 0.003;
    20 0.004;
    30 0.006;
    40 0.007;
    50 0.009;
    75 0.014;
    100 0.019;
    150 0.027;
    200 0.036;
    255 0.058];

figure;
subplot(1,3,1)
plot(red_mW(:,1), red_mW(:,2), 'ro--');
hold on
plot(blue_mW(:,1), blue_mW(:,2), 'bo--');
hold on
plot(green_mW(:,1), green_mW(:,2), 'go--');
hold on

x_scale = linspace(1,length(red_mW), 1000);

red_curve = interp1(red_mW, x_scale, 'linear'); % not enough datapoints for good pchip method
blue_curve = interp1(blue_mW, x_scale, 'linear');
green_curve = interp1(green_mW, x_scale, 'linear');

% red_curve = fit(red_mW(:,1), red_mW(:,2), 'poly3');
% blue_curve = fit(blue_mW(:,1), blue_mW(:,2), 'poly3');

% plot(red_curve)
% hold on
% plot(blue_curve);

%% map power to intensity
pixel_values = double([0, 255]);

% check which max power to give mapping
channel = input('Which colour channel used? (e.g. r, g, b): ', 's');

channel_val = input('What brightness value was used?: (e.g. 10 -> 255): ');

switch channel
    case 'r'
        idx = find(red_curve(:,1)==channel_val);
        max_power = red_curve(idx, 2);
    case 'b'
        idx = find(blue_curve(:,1)==channel_val);
        max_power = blue_curve(idx, 2);
    case 'g'
        idx = find(green_curve(:,1)==channel_val);
        max_power = green_curve(idx, 2);
end

power_values = [0, max_power]; % in mW; !!! Make sure to use correct max power value here

intensity_vals = double(0:max_intensity);  % pixel values
power_map = interp1(pixel_values, power_values, intensity_vals, 'linear');

%% now apply to median frame

% find median image (background) of video
% ! Do this because videos might have some jitter, etc., so the median
% background mask might help extract movement better
backgrounds = [];
n = 250;
idx = 5000:n:len;

% extract every nth image to create the median
for i=1:length(idx)
    frame = read(vid, idx(i));
    frame_g = im2gray(frame);

    backgrounds(:,:,i) = frame_g;
end

% find median of all images
frame_med = median(backgrounds,3);

medianFrame = double(frame_med);
medianFrame = round(medianFrame);

medianFrame = max(0, min(239, medianFrame));

% Apply power map
mW_frame = power_map(medianFrame + 1);
% mW_frame = mW_frame / max(mW_frame(:));

% Apply Gaussian smoothing
h = fspecial('gaussian', [15 15], 3);  % size and sigma of filter
smoothed_mW = imfilter(mW_frame, h, 'replicate');

%% Now plot average well intensity as function of length
figure;
imshow(uint8(frame_med));
[pol_x, pol_y] = ginput(4); % get well region (only where tardigrades are)

arena_boundary = polyshape(pol_x,pol_y);
arena_points = frame_med(min(pol_y):max(pol_y),min(pol_x):max(pol_x));

average_intensity = mean(arena_points,2, 'omitnan');
avgInt_map = power_map(round(average_intensity));

length_points = round(min(pol_y):max(pol_y));
length_points = length_points ./ max(length_points);

%%
% Create a 1×3 tiled layout
hFig = figure('Position',[100 250 1500 500]);
tlo = tiledlayout(1,3, ...
    'TileSpacing','compact', ...
    'Padding','compact');

ax1 = nexttile;
plot(red_mW(:,1), red_mW(:,2), 'ro--'); hold on
plot(blue_mW(:,1), blue_mW(:,2), 'bo--'); hold on
plot(green_mW(:,1), green_mW(:,2), 'go--'); hold on
plot(red_curve(:,1), red_curve(:,2), '-r','LineWidth',2); hold on
plot(blue_curve(:,1),blue_curve(:,2), '-b','LineWidth',2); hold on
plot(green_curve(:,1), green_curve(:,2), '-g', 'LineWidth',2); 
xlabel('Channel Intensity (0–255)');
ylabel('Measured mW');
axis square

legend(ax1, ...
    {'measured red','measured blue', 'measured green','fitted red','fitted blue', 'fitted green'}, ...
    'Orientation','horizontal', ...
    'Location','northoutside');

ax2 = nexttile;
imagesc(smoothed_mW);
axis image off
axis square
colormap(cool)
cb = colorbar(ax2, 'Location', 'eastoutside');
cb.Label.String = 'measured milliWatts (mW)';

ax3 = nexttile;
sgf_int = sgolayfilt(avgInt_map(1,:),2,30-1);
plot(sgf_int, length_points, '-k','LineWidth',2); hold on
plot(avgInt_map', length_points,'-r','LineWidth',1);
xlabel('Average Power (mW)');
ylabel('Normalized arena length (0→1 : light→dark)');
set(ax3,'YDir','reverse');
axis square
legend(ax3, ...
    {'Smoothed avg. Power','Raw avg. Power'}, ...
    'Orientation','horizontal', ...
    'Location','northoutside');

%%
outputname=[ "lightGrad_map", '.mat'];
save(char(outputname), "sgf_int", "avgInt_map", "smoothed_mW", "arena_points", "length_points", "pol_x", "pol_y");


%%

x_scale = 1:1440;  % x-axis (columns)
y_scale = 1:1080;  % y-axis (rows)

% Create meshgrid for surface plot
[X, Y] = meshgrid(x_scale, y_scale);


figure('Color','white')
s = surf(X, Y, mW_frame, medianFrame);
shading interp
colormap jet
colorbar
xlabel('X (pixels)')
ylabel('Y (pixels)')
zlabel('Power (mW)')
axis tight
view(3)
%%
% filename = '3D_rotation_clean.gif';
% for az = 0:5:360
%     view([az 30]);
%     drawnow;
%     frame = getframe(gcf);
%     img = frame2im(frame);
%     [imind, cm] = rgb2ind(img, 256);
% 
%     if az == 0
%         imwrite(imind, cm, filename, 'gif', 'Loopcount', inf, 'DelayTime', 0.15);
%     else
%         imwrite(imind, cm, filename, 'gif', 'WriteMode', 'append', 'DelayTime', 0.15);
%     end
% end
% 
% disp('GIF saved with clean white background');

% 
% figure
% s = surf(X, Y, mW_frame, medianFrame);
% shading interp
% colormap hot
% colorbar
% xlabel('X (pixels)')
% ylabel('Y (pixels)')
% zlabel('Power (mW)')
% title('Rotating 3D Surface')
% axis tight
% view(3)
% 
% for az = 0:5:360
%     view([az 30]);
%     drawnow;
%     frame = getframe(gcf);
%     img = frame2im(frame);
%     [imind, cm] = rgb2ind(img, 256);
% 
%     % Increase DelayTime here for slower animation
%     if az == 0
%         imwrite(imind, cm, filename, 'gif', 'Loopcount', inf, 'DelayTime', 0.3);
%     else
%         imwrite(imind, cm, filename, 'gif', 'WriteMode', 'append', 'DelayTime', 0.3);
%     end
% end
% 
% disp('Slower GIF saved as 3D_rotation_slow.gif');