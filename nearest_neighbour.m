%% calculate NND for group condition
clear all

%% load multiple CoM tracks
[tracks, path] = uigetfile('*_tracks*.mat','MultiSelect','on');
if iscell(tracks)==0
    temp=tracks;clear tracks;
    tracks=cell(1,1);tracks{1}=temp;
end

%% load data
all_mean_com = [];
all_mean_com_filt = [];
all_tracked_coords = [];
segments = [];


for i=1:length(tracks)
    load(tracks{i});

    all_mean_com = [all_mean_com; mean_com, repmat(i, length(mean_com),1)];
    all_mean_com_filt = [all_mean_com_filt; mean_com_filt, repmat(i, length(mean_com_filt),1)];
    all_tracked_coords{i} = XY;

    if i==1
        xp = [xp; xp(1)];
        yp = [yp; yp(1)];

        x_min = min(xp);
        x_max = max(xp);
        y_mid = (max(yp) - min(yp)) / 2;
        y_mid = y_mid + min(yp);
        segments = linspace(min(yp), max(yp), 5);
    end
end

arena = polyshape(xp, yp);

%% establish calculations for NND

[num_frames, len] = size(XY);
num_animals = len / 2;

nn = [];
nn_coord = {};
nn_angles = [];

for f = 1:num_frames
    for a = 1:num_animals
        x_idx = 2*a - 1;  % X column for animal a
        y_idx = 2*a;      % Y column for animal a

        valid = ~isnan(XY(f, y_idx));

        if valid
            if a==1
                xvals = XY(f, 3:2:end)';
                yvals = XY(f, 4:2:end)';
            end

            % format X and Y data to do knn query
            xvals = XY(f, 1:2:x_idx-2)';
            xvals = [xvals; XY(f, x_idx+2:2:end)'];

            yvals = XY(f, 2:2:y_idx-2)';
            yvals = [yvals; XY(f, y_idx+2:2:end)'];

            % perform knn query
            X = [xvals yvals];
            Y = XY(f, x_idx:y_idx);
            [nn_idx, nn_D] = knnsearch(X, Y);

            % store and display nearest neighbour distance (euclidean) per
            % animal
            nn(f,a) = nn_D;
            % display(nn_D);

            % store and calculate position of nn, as well as relative angle
            nn_coord{f,a} = [Y; X(nn_idx,:)];
            dir_vector = X(nn_idx,:) - Y;
            rel_angle = atan2(dir_vector(1,2), dir_vector(1,1));
            nn_angles(f,a) = rad2deg(rel_angle);

        else
            nn(f,a) = nan;
            nn_coord{f,a} = {};
            nn_angles(f,a) = nan;
        end
    end
end
