function [bleParam, agc, freqCompensator, prbDet, results] = ...
        BLE_Config(Params, Fs)
% Блок с заданными известными параметрами BLE системы и с вычисляемыми
% параметрами, использующимися в дальнейшей обработке

% Извлечение параметров 
    bleParam = Params.bleParam;
    BT = Params.BT;
    span = Params.span; 

% Скорость передачи данных и длина преамбулы
    switch bleParam.Mode
        case 'LE1M'
            bleParam.SymbolRate = 1e6;
            bleParam.preamble_len = 8;
        otherwise
            error(['Проверьте корректность введеного параметра ' ...
                'bleParam.Mode в SetUp. Предусмотрен только LE1M :))']);
    end

% Количество отсчетов на символ
    bleParam.SamplesPerSymbol = Fs/bleParam.SymbolRate;
% Длина адреса доступа 
    bleParam.access_address_len = 4*8;
% Длина CRC
    bleParam.crc_len      = 3*8;
% Максимальная длина PDU
    bleParam.pdu_max_len  = 258*8;
% Минимальная длина PDU
    bleParam.pdu_min_len  = 2*8;
% Длина заголовка PDU 
    bleParam.header_len   = 16;
% Максимальная длина полезной нагрузки 
    bleParam.MaximumPayloadLength = 255 * 8;

% Вычисляемые параметры
    % Максимальная длина пакета 
        bleParam.pack_max_len = bleParam.preamble_len + ...
            bleParam.access_address_len + bleParam.MaximumPayloadLength ...
            + bleParam.crc_len;
    % Минимальная длина пакета (дилна пустого пакета)
        bleParam.emptyPacketLen = bleParam.preamble_len + ...
            bleParam.access_address_len + bleParam.header_len ...
            + bleParam.crc_len;
    % Стандартный адрес доступа HEX
        bleParam.accessAddress.Hex = "8E89BED6";
    % Стандартный адрес доступа BIN
        bleParam.accessAddress.Bin = ...
            int2bit(hex2dec(bleParam.accessAddress.Hex), 32, false);
    % Длина кадра
        bleParam.FrameLen = bleParam.SamplesPerSymbol * bleParam.pack_max_len;
        bleParam.MinimumPacketLen = ...
            bleParam.emptyPacketLen * bleParam.SamplesPerSymbol;
        
% Гауссовский фильтр 
    bleParam.h = gaussdesign(BT, span, bleParam.SamplesPerSymbol);

% Генерация преамбулы
    bleParam.Preamble = ble.internal.preambleGenerator(bleParam.Mode, ...
        bleParam.accessAddress.Bin);

% % Преамбула в битовом виде для проверки после демодуляции 
%     switch bleParam.Mode
%         case 'LE1M'
%             if bleParam.accessAddress.Bin(end) == 1
%                 bleParam.PreambleBits = [1; 0; 1; 0; 1; 0; 1; 0];
%             else
%                 bleParam.PreambleBits = [0; 1; 0; 1; 0; 1; 0; 1];
%             end
%         case 'LE2M'
%             if bleParam.accessAddress.Bin(end) == 1
%                 bleParam.PreambleBits = repmat([1; 0], 8, 1);
%             else
%                 bleParam.PreambleBits = repmat([0; 1], 8, 1);
%             end
%     end
    
% Создание референсной последовательности 
    ref_bits   = [bleParam.Preamble; bleParam.accessAddress.Bin];
    bleParam.RefSeq = ...
        ble.internal.gmskmod(ref_bits, bleParam.SamplesPerSymbol); 

% Инициализация блоков 
    % Автоматическая регулировка усиления
        agc = comm.AGC( ...
            MaxPowerGain       = 20, ...
            DesiredOutputPower = 2);
    % Блок грубой подстройки частоты 
        freqCompensator = comm.CoarseFrequencyCompensator( ...
            Modulation       = "OQPSK", ...
            SampleRate       = Fs,      ...
            SamplesPerSymbol = 2 * bleParam.SamplesPerSymbol, ...
            FrequencyResolution = 100    ...
            );
    % Обнаружитель преамбулы 
        prbDet = comm.PreambleDetector( ...
            bleParam.RefSeq, ...
            Detections = "First" ...
            );

% Инициализация структуры для сохранения результатов
    % Структура результатов
        results = struct();
    % Счетчик пакетов
        results.packetCount = 0;
    % Счетчик успешных CRC
        results.crcCount    = 0;
    % Счетчик целевых пакетов 
        results.targetCount = 0;


