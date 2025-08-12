clear all

%%
% "C:\Users\Admin\Desktop\KITP_QBIO2025\Tardigrade_Project\scripts\lightGradient_mapping.m";
% lightGradient_mapping

%% load multiple CoM tracks
[tracks, path] = uigetfile('*_tracks*.mat','MultiSelect','on');
if iscell(tracks)==0
    temp=tracks;clear tracks;
    tracks=cell(1,1);tracks{1}=temp;
end

%% load data
all_mean_com = [];
all_mean_com_filt = [];
all_animal_coords = [];
segments = [];


for i=1:length(tracks)
    load(tracks{i});

    all_mean_com = [all_mean_com; mean_com, repmat(i, length(mean_com),1)];
    all_mean_com_filt = [all_mean_com_filt; mean_com_filt, repmat(i, length(mean_com_filt),1)];
    all_animal_coords{i} = XY;

    if i==1
        x_min = min(xp);
        x_max = max(xp);
        y_mid = (max(yp) - min(yp)) / 2;
        y_mid = y_mid + min(yp);
        segments = linspace(min(yp), max(yp), 7)';
    end
end


%% load data for light map
[light_data, path2] = uigetfile('*lightGrad*.mat', 'Select file with light gradient data');
load(light_data);

figure;
imagesc(smoothed_mW);
axis image off;
colormap(cool);         
cb = colorbar;
cb.Label.String = 'measured milliWatts (mW)';
hold on

% plot segments
x_min = min(pol_x);
x_max = max(pol_x);
y_mid = (max(pol_y) - min(pol_y)) / 2;
y_mid = y_mid + min(pol_y);
segments = linspace(min(pol_y), max(pol_y), 6)';

pol_x = [pol_x; pol_x(1)];
pol_y = [pol_y; pol_y(1)];

for i=1:length(segments)
    plot([x_min, x_max], [segments(i) segments(i)], '--r', 'LineWidth', 1);
    hold on
end
plot(pol_x, pol_y, 'k-', 'LineWidth', 1.5); hold on

plot(XY(:,1:2:end), XY(:,2:2:end), '*-');
hold on
% plot([x_min, x_max], [y_mid, y_mid], 'r--', 'Linewidth', 2); hold on
% plot(mean_com(:,1), mean_com(:,2), 'bo');
hold on
plot(mean_com_filt(:,1), mean_com_filt(:,2), '-k', 'LineWidth', 2);

%% calculate valence
%
% Here we can start off with simple preference index by assessing how many
% animals are in both sides of the arena
%

[num_frames, len] = size(XY);
num_animals = len / 2;

% Preallocate preference index vector
preference_index_all = nan(num_frames, 1);
preference_index_com = nan(num_frames, 1);
preference_index_rank = nan(num_frames, 1);


y_light = min(pol_y);              % origin at top
y_dark  = max(pol_y);          % max Y = bottom of arena

% calculate continuous preference index for group CoM
for f = 1:num_frames
    y_val = mean_com_filt(f, 2);  % y position of CoM

    if ~isnan(y_val)
        % Map y_val to range [+1 (light)] to [-1 (dark)]
        % Flip y direction: smaller y → +1, larger y → -1
        preference_index_com(f) = 1 - 2 * ((y_val - y_light) / (y_dark - y_light));
    end
end

% calculate normalized preference index for group based on each individual
% animal's position
light_count = 0;
dark_count = 0;
sector5 = [x_min segments(end);
    x_max segments(end);
    x_max segments(end-1);
    x_min segments(end-1);
    x_min segments(end)];
sector4 = [x_min segments(end-1);
    x_max segments(end-1);
    x_max segments(end-2);
    x_min segments(end-2);
    x_min segments(end-1)];
sector3 = [x_min segments(end-2);
    x_max segments(end-2);
    x_max segments(end-3);
    x_min segments(end-3);
    x_min segments(end-2)];
sector2 = [x_min segments(end-3);
    x_max segments(end-3);
    x_max segments(end-4);
    x_min segments(end-4);
    x_min segments(end-3)];
sector1 = [x_min segments(end-4);
    x_max segments(end-4);
    x_max segments(end-5);
    x_min segments(end-5);
    x_min segments(end-4);];


sector_pref = [];

for f = 1:num_frames
    light_count = 0;
    dark_count = 0;

    in_sector1 = [];
    in_sector2 = [];
    in_sector3 = [];
    in_sector4 = [];
    in_sector5 = [];

    for a = 1:num_animals
        x_idx = 2*a - 1;  % X column for animal a
        y_idx = 2*a;      % Y column for animal a

        y_val = XY(f, y_idx);

        if ~isnan(y_val)
            if y_val < y_mid
                light_count = light_count + 1;
            else
                dark_count = dark_count + 1;
            end
        end

        if ~isnan(y_val)
         if inpolygon(XY(f,x_idx), XY(f,y_idx), sector1(:,1), sector1(:,2))
            in_sector1 = [in_sector1; 1];
         elseif inpolygon(XY(f,x_idx), XY(f,y_idx), sector2(:,1), sector2(:,2))
            in_sector2 = [in_sector2; 1*2];
         elseif inpolygon(XY(f,x_idx), XY(f,y_idx), sector3(:,1), sector3(:,2))
            in_sector3 = [in_sector3; 1*3];
         elseif inpolygon(XY(f,x_idx), XY(f,y_idx), sector4(:,1), sector4(:,2))
            in_sector4 = [in_sector4; 1*4];
         elseif inpolygon(XY(f,x_idx), XY(f,y_idx), sector5(:,1), sector5(:,2))
            in_sector5 = [in_sector5; 1*5];
         end
        end
    end

    total_seen = light_count + dark_count;

    if total_seen > 0 
        sector_pref(f) = sum([in_sector1; in_sector2; in_sector3; in_sector4; in_sector5]) / total_seen;
    else 
        sector_pref(f) = nan;
    end

    if total_seen > 0
        % Example: preference index from -1 (all dark) to +1 (all light)
        preference_index_all(f) = (light_count - dark_count) / total_seen;
    end
end

% sector pref goes from rank 1 (light) --> rank 5 (dark)
sector_pref = sector_pref';

figure;
histogram(sector_pref);
xticks(1:5);

figure;
[fI, xI] = ksdensity(sector_pref);
plot(xI, fI, 'LineWidth', 2);

ylabel('Density');
title('Kernel density of ranked proportion CoM');
grid on
% xticks(1:5);


%% plot preference indices over time
figure('Position',[100 250 1500 500]); axis tight
subplot(1,2,1)
hold on
plot(preference_index_com, '-r', 'LineWidth', 1.5); 
hold on;
plot(preference_index_all, '-b', 'LineWidth', 1.5);
hold on

legend('PI: Group CoM', 'PI: Group Proportion (2 sector)', 'Location', 'best')
hold on
xlabel('Time (frames)');
ylabel('Preference Index (Light - Dark / Total)');
hold off
% yline(0, '--k', 'LineWidth', 1);

subplot(1,2,2)
plot(sector_pref, 'g', 'LineWidth', 1.5);
set(gca, 'YDir', 'reverse');
hold on
legend('PI: 5-Sector Prop.', 'Location', 'best')
xlabel('Time (frames)');
xticks
ylabel('Ranked 5-sector Pref. Index (1:light --> 5:dark)');
hold off
%% plot CoM position over time with respect to light intensity
pix_intensity = avgInt_map(round(mean_com_filt(:,2)));

figure; axis tight
hold on
% plot(pix_intensity, '-m', 'LineWidth', 1.5);
% hold on
plot(mean_com_filt(:,1), '--b', 'LineWidth', 1);
hold on
plot(mean_com_filt(:,2), '--g', 'LineWidth', 1);
hold on
xlabel('Time (frames)');
ylabel('Position (px)');
legend('CoM X position', 'CoM Y position');

%
% figure;
% scatter(avgInt_map, mean_com_filt(:,2), 36, 'filled');
% xlabel('Intensity (mW)');
% ylabel('CoM Y position (px)');
% grid on

%% --- Normalized KDE of CoM Y & PDF of Light Intensity at CoM in subplots ---

% 1) Clean CoM Y and get corresponding intensities
CoM_Y_raw    = mean_com_filt(:,2);
idx          = round(CoM_Y_raw);
valid        = idx >= 1 & idx <= numel(avgInt_map) & ~isnan(CoM_Y_raw);
CoM_Y        = CoM_Y_raw(valid);
pix_int_atY  = avgInt_map(idx(valid));

% 2) KDE for CoM Y
[fY, xY] = ksdensity(CoM_Y);

% 3) Normalize the X axis (Y positions) to [0,1]
ymin    = min(xY);
ymax    = max(xY);
xNorm   = (xY - ymin) ./ (ymax - ymin);

% 4) Normalize the density itself to [0,1]
fY_norm = fY ./ max(fY);

% 5) KDE for intensity
[fI, xI] = ksdensity(pix_int_atY);

% 6) Plot both in a 1×2 figure
figure('Position',[200 200 900 400]);

% — Left: normalized KDE of CoM Y —
subplot(1,2,1)
plot(xNorm, fY_norm, 'LineWidth', 2);
xlabel('Normalized Y position (0→1)');
ylabel('Normalized density (0→1)');
title('Normalized KDE of CoM Y');
xlim([0 1]); ylim([0 1]);
grid on

% Add red dotted midline
y_mid_norm = (y_mid - ymin) / (ymax - ymin);
xline(y_mid_norm, 'r:', 'LineWidth', 2);

% — Right: KDE of light intensity at CoM —
subplot(1,2,2)
plot(xI, fI, 'LineWidth', 2);
xlabel('Light intensity (mW)');
ylabel('Density');
title('Kernel density of intensity at CoM');
grid on
