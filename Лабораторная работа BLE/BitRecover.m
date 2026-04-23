function [cfgLLAdv, pktCnt, crcCnt, trgCnt, startIdx] = BitRecover( ...
    rcv, prbIdx, pktCnt, crcCnt, trgCnt, bleParam, displayFlag)
% Функция возвращает объект конфигурации PDU рекламного канала cfgLLAdv 
% из полученного сигнала Bluetooth LE rcv 
%
% Входные аргументы: 
%       rcv                   - сигнал на выходе согл. Гауссовского фильтра
%       prbIdx                - индекс обнаруженной преамбулы
%       pktCnt, crcCnt        - обновляемые счетчики
%       bleParam, bleParam   - параметры
%
% Выходные аргументы:
%       cfgLLAdv           - структура с декодированной информацией PDU
%       pktCnt, crcCnt     - обновленные счетчики
%       startIdx           - индекс для продолжения обработки

% Инициализация объекта конфигурации рекламного канала cfgLLAdv
    cfgLLAdv = [];
% Длина референсной последовательности 
    refSeqLen = length(bleParam.RefSeq);
% Стартовый индекс для текущего пакета
    startIdx = min(length(rcv), 2*bleParam.FrameLen);

% Инициализация регистра для dewhiteng 
    dewhitenStateLen = 6;
    chanIdxBin = int2bit(bleParam.ChannelIndex, dewhitenStateLen)';
    initState = [1, chanIdxBin];
% Создание объекта whiten
    dewhiten = bluetoothWhiten(InitialConditions=initState');

if prbIdx >= refSeqLen
    % Кадр, всегда начинающийся с преамбулы 
        syncFrame = rcv(1 + prbIdx - refSeqLen : end);
    
    if length(syncFrame) >= bleParam.MinimumPacketLen
        % GMSK демодуляция
            syncFrame = syncFrame(1:end-mod(length(syncFrame), ...
                bleParam.SamplesPerSymbol));
            demodBits = ble.internal.gfskdemod(syncFrame, bleParam.Mode, ...
                bleParam.SamplesPerSymbol, 0.5, 1,1);
            demodSyncData = demodBits(1+ bleParam.preamble_len:end);

        % Принятая преамбула 
            rcvPreamble = demodBits(1:bleParam.preamble_len);
    
        % Восстановление бит полезной нагрузки
        % Пакет считается обнаруженным, когда полученная преамбула 
        % совпдает с эталонной. Порог обнаружения 0.75 (параметр).
        Threshold = 0.75;
        if sum(xor(rcvPreamble, ~bleParam.Preamble)) > ...
                length(bleParam.Preamble) * Threshold
            % Декодирование 
            accAddress = int8(demodSyncData(1:bleParam.access_address_len));
            decodeData = int8(demodSyncData(1+bleParam.access_address_len:end));
    
            % По получению пакета выполняется проверка адреса доступа. Если нет
            % совпадения с эталонным - пакет потерян.
            if isequal(accAddress, bleParam.accessAddress.Bin)
                % Dewhitening
                dewhitenedBits = dewhiten(decodeData);
                reset(dewhiten);
                % Длина извлеченного PDU 
                PDULenField = double(dewhitenedBits(9:16)); % второй  байт 
                                                            % заголовка PDU 
                PDULenInBytes = bit2int(PDULenField,8,false);
                PDULenInBits = PDULenInBytes*8;
        
                % Проверка длины бит dewhitenedBits. Если она не менее суммы длин
                % PDU, CRC и заголовка (Header), то переход к проверке CRC
                if length(dewhitenedBits) >= ...
                        PDULenInBits+bleParam.crc_len+bleParam.header_len
                    % Биты PDU + CRC 
                    pduBitsWithCrc = dewhitenedBits(...
                            1 : bleParam.header_len + PDULenInBits ...
                            + bleParam.crc_len ...
                        );
                    [status, cfgLLAdv] = ...
                        bleLLAdvertisingChannelPDUDecode(pduBitsWithCrc);

                    % Проверка статуса CRC 
                    if strcmp(status, 'Success')
                        % Инкремент счетчика CRC 
                            crcCnt = crcCnt + 1;
                        % Вывод информации 
                            if displayFlag && ~isempty(cfgLLAdv)
                                trgCnt = Logging(cfgLLAdv, trgCnt);
                            end
                    end  
                end

                % Переопределение стартового индекса для следующей итерации
                    startIdx = 2*bleParam.FrameLen - (...
                        (length(dewhitenedBits) - PDULenInBits) ...
                        * bleParam.SamplesPerSymbol ...
                        ); 
            end

        % Инкремент счетчика принятых пакетов
            pktCnt = pktCnt+1;
        end
    end
end
end

function trgCnt = Logging(cfgLLAdv, trgCnt)
%   Функция выполняет протоколирование полей Advertising PDU Type,
% Advertising Address, Advertising Address PayLoad, Payload Data. Последнее
% поле проколируется в HEX и ASCII.
%   Протоколирование осуществляется только для пакетов пользователя Kosulya
% 
% Входные переменные:
%       cfgLLAdv - структура с декодированной информацией PDU

% Проверка адреса 
    if ~strcmp(cfgLLAdv.AdvertiserAddress, '73DE42B31161')
        return;
    end

% Инкремент счетчика целевых пакетов 
    trgCnt = trgCnt + 1; 
% Вывод информации 
    fprintf("  Advertising PDU Type: %s\n", cfgLLAdv.PDUType);
    fprintf("  Advertising Address: %s\n", cfgLLAdv.AdvertiserAddress);

% Проверка нужного типа PDU
    if any(strcmp(cfgLLAdv.PDUType, ...
            {'Advertising indication', ...
             'Advertising scannable indication', ...
             'Advertising non connectable indication'}))

        % Проверка наличия данных
        if ~isempty(cfgLLAdv.AdvertisingData)
            % AdvertisingData [29×2 char], каждая строка это hex
            % Преобразование char в числовой массив (байты)
                advDataHex = cfgLLAdv.AdvertisingData;
            % Преобразуем hex строки в числа
                advDataBytes = hex2dec(advDataHex)';
            
            % Проверка длины адреса
            if length(advDataBytes) >= 6
                % Извлечение адреса
                    addrPayloadBytes = advDataBytes(1:6);
                % Преобразование строки в hex
                    AdvertiserAddress = sprintf('%02X', addrPayloadBytes);
                    fprintf("  Advertising Address PayLoad: %s\n", ...
                        AdvertiserAddress);
                
                % Проверка наличия данных после адреса
                if length(advDataBytes) > 6
                    % Выделение данных после адреса
                        payloadData = advDataBytes(7:end);
                    % Вывод в hex 
                        fprintf("  Payload Data: ");
                        fprintf('%02X', payloadData);
                        fprintf("\n");
                    
                    % Вывод в ASCII
                        DataName_char = char(payloadData);
                    % Замена непечатных символов
                        DataName_char(~isstrprop(DataName_char, 'print')) = '.';
                        fprintf("  Payload Data: %s\n", DataName_char);
                        fprintf("\n");
                end
            end
        end
    end
    fprintf('=========================================================\n');
end

