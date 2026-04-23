clc; clear; close all; 

% Настройка параметра 
    Params = SetUp();

% Преварительная обработка полученной записи 
    [Signal, Fs] = Procesing(Params);

% Построение спектра 
    pwelch(Signal, [], [], [], Fs, 'centered');

% Неизменяемые параметры BLE 
    [bleParam, agc, freqCompensator, prbDet, results] = ...
        BLE_Config(Params, Fs);

% Демодулирование и восстановление данных
     results = Receiver( ...
         Signal, bleParam, agc, freqCompensator, prbDet, results);