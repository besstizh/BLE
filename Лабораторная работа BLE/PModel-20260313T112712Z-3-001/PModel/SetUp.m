
% Название файла с записью
file_name = "12-44-14_2402000000Hz.wav";

% Выбор частоты среза для фильтра в начале обработки сигнала
lowpassfreq = 0.6e6; % [Hz]

% Выбор режима работы BLE и индекса канала
bleParam.Mode         = 'LE1M';
bleParam.ChannelIndex = 37;

% Matched filter coefficients
BT   = 0.5;
span = 1;


