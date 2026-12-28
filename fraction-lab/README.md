# MindKata · Дроби · Тест / Fraction Ink Lab

## Проверка на Android

Спецификация 1.23, этап 07. Установите MindKata-Fractions.apk рядом с клиентом и «Почерком». Для первой загрузки модели нужен интернет. После «Модель готова» включите авиарежим. Перепишите 13 образцов обычно и 13 быстро. В одном круге рисуйте черту первой, в другом последней. Последние три записи каждого круга намеренно неполные или с нулевым знаменателем.

После «Далее» проверка идёт в фоне. На разборе сравните образец, почерк и чтение. Отметьте ошибки чтения. Для подтверждённого пропуска или нуля можно переписать корректный образец без штрафа. Время идёт только при вводе. Скопируйте отчёт до «Завершить». В отчёте сравнение с образцом автоматическое, отметки независимы. Контрольные записи и исправления считаются отдельно. Штрихи хранятся только в памяти до завершения разбора. При уничтожении процесса серия теряется.

## Android test

Specification 1.23, stage 07. Install the separate debug APK (dev.tunyaa.fractionlab, Android 6+). Download the model once. Switch to airplane mode when ready. Copy 13 samples normally and 13 quickly. Try drawing the bar first and last. Copy the three deliberately invalid samples per round exactly.

Next sends a snapshot to a background worker. Review each original against the prompt and reading. Flag misreads or confirm a missing or zero denominator to copy a valid replacement without penalty. Only writing time counts. Copy the report before finishing. Automatic form and exact value matches use the prompt. Manual flags, invalid controls and retries are separate. No ink is exported or persisted. Finishing clears strokes and process death loses the session.

## Ограничения / Limitations

Пишите неотрицательные числа. Оставляйте зазор между целой частью и дробью. Черта нужна отдельным штрихом. Отказ означает отсутствие цифрового кандидата или сбой. Время обработки не включает очередь. При смене тестовой подписи удалите только прежнюю версию теста дробей.

Use nonnegative numbers, leave a gap after the whole part and draw a detached bar. Geometry groups strokes before ML Kit EN_US reads each group in original order. Touching strokes and digit crossbars may confuse segmentation. Unknown means no numeric candidate or a processing failure. Processing times exclude queuing. Debug signatures can change between builds.

Build and test / Сборка и тесты (JDK 17, Gradle 8.11.1, Android SDK 35)

    gradle -p fraction-lab testDebugUnitTest assembleDebug

## 0.2

Если первый проход не нашёл черту, второй ищет наклонный или короткий штрих между двумя рядами цифр. Для сравнения версия 0.1 проверяет ту же запись при изменении разбиения. Для одинакового разбиения используется общее чтение. Время не включает сравнительное чтение. Числа после «черта» или «доп. проверка» обозначают количество штрихов целой части, числителя и знаменателя. Отметьте совпавшую запись только если действительно написали другое число.

A second pass checks for slanted or short bars between two aligned rows when the first pass finds no bar. The 0.1 baseline reads the same ink separately only when grouping differs. Identical layouts share one reading. Latency excludes the baseline. Counts describe strokes in whole, numerator and denominator groups. Flag a matching prompt only if the actual handwriting differs.
