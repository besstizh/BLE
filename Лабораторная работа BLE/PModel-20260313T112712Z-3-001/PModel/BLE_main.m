clc; clear; close all

% Настройка параметров
SetUp;

% Предварительная обработка полученной записи
Processing; % filtered - выходной параметр

% Неизменяемые параметры BLE 
BLE_Config; % bleParam.RefSeq - выходной параметр

% Демодулирование и восстановление данных
Receiver; 




