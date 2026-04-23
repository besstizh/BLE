function results = Receiver( ...
    signal, bleParam, agc, freqCompensator, prbDet, results)
% Основной блок обработки сигнала BLE 
        
% Копия исходного сигнала 
    dataCaptures = signal;
% Флаг для протоколирования
    displayFlag = true;

% Основной цикл обработки сигнала 
    while length(dataCaptures) > bleParam.MinimumPacketLen
        % Инициализация индексов начала и конца итерации
            startIndex = 1;
            endIndex   = min(length(dataCaptures), 2 * bleParam.FrameLen); 
        % Выделение фрагмента текущей итерации
            rcvSig = dataCaptures(startIndex:endIndex);
        % Автоматическая регулировка усиления (выключена)
            rcvAGC = rcvSig; % agc(rcvSig); 
        % Удаление постоянной составляющей
            rcvDCFree = rcvAGC - mean(rcvAGC); 
        % Оценка и коммпенсация частотного сдвига 
            rcvFreqComp = freqCompensator(rcvDCFree);
        % Согласованная фильтрация Гауссовского импульса
            rcvFilt = conv(rcvFreqComp, bleParam.h, "same");
        % Обнаружение преамбулы 
            [~, dtMt] = prbDet(rcvFilt);
            release(prbDet)
            prbDet.Threshold = max(dtMt);
            prbIdx = prbDet(rcvFilt);
        
        % Условие на то, что преамбула была найдена 
            if ~isempty(prbIdx) && prbIdx > 0
                % fprintf('Преамбула обнаружена на позиции: %d\n', prbIdx);

                % Декодирование
                [cfgLLAdv, results.packetCount, results.crcCount, ...
                    results.targetCount, remStartIdx] = BitRecover( ...
                    rcvFilt, prbIdx, results.packetCount, ...
                    results.crcCount, results.targetCount, ...
                    bleParam, displayFlag);

                % Обрезание сигнала для новой итерации 
                    dataCaptures = dataCaptures(1 + remStartIdx:end);                 
            end

        % Сброс системных объектов 
            release(agc);
            release(freqCompensator);
            release(prbDet);

    end

% Вывод статистики по принятым пакетам
    fprintf('Всего пакетов: %d, успешных CRC: %d, целевых пакетов: %d\n', ...
         results.packetCount, results.crcCount, results.targetCount);




 
     