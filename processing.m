%% Processing TardigradeTracker data

clear all
close all

%% load tracked datafiles
[data, paths] = uigetfile('*_output.csv', 'Select TTracker data', ...
    'MultiSelect', 'on');

if iscell(data)==0
    temp=data; clear data;
    data=cell(1,1); data{1}=temp;
end

%% process data
len = length(data);
% need to add 'overall' arrays to summarize data across videos

% add 3rd-order butterworth filter to smooth jittery data --> since
% tardigrades don't move fast, the signal shouldn't have a large proportion
% of high-frequency data

% fps = sample rate of camera
fps = 60;
nyq = fps/2.25; % rate at which peak-trough occurs in sample frequency (Nyquist freq.)
cutoff = 15; % cutoff based on relevant signal (e.g. tardigrades likely moving at < 15Hz)

% butterworth filter; filter based on ratio of cutoff to nyquist
[j, k] = butter(2, cutoff/nyq);

% load all data
for i=1:len
    trackedData = readmatrix(data{i});

    % last frame of each file seems weird?
    trackedData = trackedData(1:end-1,:);

    for a=1:size(trackedData,2)
        X = find(trackedData(:,a));
        for b=11:size(trackedData(:,a),1)-11
            if isnan(trackedData(b,a))
                trackedData(b,a) = interp1([X(b-10:b-1,1); X(b+1:b+10,1)], [trackedData(X(b-10:b-1,1),a); trackedData(X(b+1:b+10,1),a)], X(b,1), 'makima');
            end
        end
    end

    frame = trackedData(:,1);
    second = trackedData(:,2);
    cen_x = trackedData(:,3);
    cen_y = trackedData(:,4);
    body_length = trackedData(:,5);
    con_area = trackedData(:,6);
    head_x = trackedData(:,7);
    head_y = trackedData(:,8);
    tail_x = trackedData(:,9);
    tail_y = trackedData(:,10);
    curve_length = trackedData(:,11);

    figure;
    plot(cen_x, cen_y, 'o-');
    hold on

    % test that smoothing looks ok
    smooth_cen_x = filter(j,k,cen_x);
    smooth_cen_y = filter(j,k,cen_y);

    plot(smooth_cen_x, smooth_cen_y, 'ro-');

    % smooth remaining relevant data
    % smooth_body_length = filter(j,k,trackedData(:,5));
    % smooth_con_area = filter(j,k,trackedData(:,6));
    smooth_head_x = filter(j,k,trackedData(:,7));
    smooth_head_y = filter(j,k,trackedData(:,8));
    smooth_tail_x = filter(j,k,trackedData(:,9));
    smooth_tail_y = filter(j,k,trackedData(:,10));
    % smooth_curve_length = filter(j,k,trackedData(:,11));

    % calculate average smoothed body length, curve length, and contour
    % area per animal/data file
    % mean_SBL(i) = mean(smooth_body_length)
    % mean_SCL(i) = mean(smooth_curve_length)
    % mean_SCA(i) = mean(smooth_con_area)

    % disp(['Avg body length in ', data{i}, ': ', mean_SBL(i)]);
    % disp(['Avg curve length in ', data{i}, ': ', mean_SCL(i)]);
    % disp(['Avg contour area in ', data{i}, ': ', mean_SCA(i)]);
end

% overall_SBL = mean(mean_SBL,2)
% overall_SCL = mean(mean_SCL,2)
% overall_SCA = mean(mean_SCA,2)


