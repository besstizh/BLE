function [signal, Fs] = Proccesing(Params)
% В этом блоке выполняется чение записи, формирование комплексной
% огибающей, перенос сигнала на центральную частоту канала, если запись
% была выполнена на другой частоте, фильтрация сигнала фильтром нижних
% частот. Вспомогательные функции: audioread, complex, lowpass

% Центральные частоты
    % 37 канал
        Fo_37ch = 2402e6;
    % 38 канал
        Fo_38ch = 2426e6;
    % 39 канал
        Fo_39ch = 2480e6;

% Чтение записи 
    [Data, Fs] = audioread(Params.file_name);

% Формирование комплексной огибающей 
    IQ = complex(Data(:, 1), Data(:, 2));
    
% Перенос сигнала на центальную частоту канала 
    switch Params.bleParam.ChannelIndex
        case 37
            if Params.Fr ~= Fo_37ch
                IQ_shift = IQ .* exp(-1j * 2*pi * (Params.Fr - Fo_37ch) * ...
                    (0 : length(IQ) - 1)' / Fs);
            end
        case 38
            if Params.Fr ~= Fo_38ch
                IQ_shift = IQ .* exp(-1j * 2*pi * (Params.Fr - Fo_38ch) * ...
                    (0 : length(IQ) - 1)' / Fs);
            end
        case 39
            if Params.Fr ~= Fo_39ch
                IQ_shift = IQ .* exp(-1j * 2*pi * (Params.Fr - Fo_39ch) * ...
                    (0 : length(IQ) - 1)' / Fs);
            end
    end

% Фильтрация сигнала фильтром нижних частот 
    if exist("IQ_shift", "var")
        signal = lowpass(IQ_shift, Params.lowpassfreq, Fs);
    else
        signal = lowpass(IQ, Params.lowpassfreq, Fs);
    end
    
    