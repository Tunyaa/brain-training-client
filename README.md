# MindKata

Android · 0.1.0-alpha.32 · [Статистика и графики / Statistics and charts](STATISTICS.md) · [Оболочка и подключение упражнений / Shell and exercise integration](SHELL.md)

На главном экране название MindKata расположено по центру над клёном. Знак D4 с чёрным бонсаем и красным солнцем используется для ярлыка Android.

The home screen centers the MindKata name above the maple. The Android launcher uses the D4 mark with a black bonsai and red sun.

«Ежедневная тренировка» открывает программу дня. Нажмите на задание для настройки или на «Настроить» для изменения списка. «Начать» запускает всю программу. В свободном каталоге название запускает упражнение, шестерёнка открывает параметры. История и рекорды доступны в «Статистике» отдельно по режимам.

Open the daily program to edit settings per row or change the list with «Настроить». Start the entire sequence with «Начать». In free practice, tap an exercise to start or its gear to configure it. Statistics separates daily and free results and records.

**Тестовая установка.** Из-за временной подписи сборка устанавливается отдельно. Оставьте предыдущую версию на телефоне для доступа к её данным. История между пакетами автоматически не переносится.

## Сравнение выгодности покупки / Best buy

«Свободная тренировка» → «Покупки» → «Сравнение выгодности покупки». Нажмите на шестерёнку, чтобы выбрать уровень и 5, 10 или 20 сравнений. Для ежедневной тренировки откройте «Настроить» → «Добавить упражнение» → «Покупки». Ежедневный объём всегда 10 сравнений. Доступен случайный выбор.

Выберите упаковку с самой низкой ценой за килограмм. Ошибка не добавляет заданий или штрафных секунд. После последнего выбора результат сохраняется один раз, затем запускается следующее упражнение или открываются итоги. Подсветка и паузы не входят во время.

Open free practice → Shopping → Best buy. Use the gear to select a level and 5, 10 or 20 rounds. Add Shopping from the daily program editor for a fixed ten rounds, or use a random slot. Existing default assignments are unchanged. Pick the lowest exact price per kilogram. Errors add neither rounds nor time. The saved result advances the program once. Pauses and feedback are untimed.

## Поиск цифр / Digit search

Найдите все вхождения образца на поле 5×6, 7×9 или 8×12. Зелёная отметка остаётся, красная исчезает через 500 мс. Ошибки не добавляют время. После паузы или перезапуска в тот же день нажмите «Продолжить» в ежедневной программе.

Find all matches on a 5×6, 7×9 or 8×12 board. Green marks persist. Red marks last 500 ms. Errors add no time. Resume daily attempts offline on the same day.

The preview uses a temporary signing key and a separate Android package. Keep older builds installed to retain their history. There is no automatic transfer. Run flutter analyze and flutter test with Flutter 3.35.7.

## 100 примеров / Arithmetic

Ежедневное задание содержит 100 примеров. В свободном режиме выберите 25, 50 или 100 примеров. Выбор сохраняется для следующих тренировок. Рекорды учитываются отдельно для каждого уровня и количества примеров. Для рекорда нужна безошибочная попытка в соответствующем режиме. Секундомер работает при решении и исправлениях. Пауза и сверка в итоговое время не входят.

**Бумажная тетрадь.** Записывайте ответы на бумаге по номерам. Прокрутите список или таблицу до кнопки «Готово». В режиме «По одному» нажимайте «Далее». При сверке отметьте ошибки касанием. Повторное касание снимает отметку. Подтвердите проверку и решите отмеченные примеры заново. Пауза сохраняет позицию прокрутки и отметки.

Daily arithmetic has 100 problems. In free practice choose 25, 50 or 100 problems in Settings. The selection applies to future sessions. Records are separate for each level and length. Only flawless attempts qualify in their respective mode. The timer includes retries and excludes pauses and review.

**Paper notebook.** Write numbered answers on paper. Scroll to «Готово» below the list or table. In single mode use «Далее». Tap mistakes during review, tap again to undo, then confirm and retry marked problems. Pausing retains the scroll position and marks.

На паузе нажмите «Сбросить попытку», затем подтвердите действие. Откроются настройки новой тренировки. Отмена сохраняет прогресс. Отсчёт при старте и продолжении занимает 1,5 секунды. Ошибки считаются отдельно и не увеличивают время.

On pause, choose “Сбросить попытку” and confirm to discard the current attempt and open settings. Cancel to keep progress. The countdown takes 1.5 seconds. Errors are counted separately and never add time.

Откройте настройки упражнения через строку программы или шестерёнку свободного каталога. Выберите способ ввода, вид и уровень, затем нажмите «Сохранить». В режиме «Выбор из трёх» касание сразу отправляет ответ. Два разных числа подбираются рядом с ответом в пределах диапазона уровня. Пауза сохраняет порядок кнопок. При исправлении варианты перемешиваются заново. Изменения уровня и способа ответа применяются со следующей тренировки. Для повтора используйте свободную тренировку.

## Почерк · автопроверка / Automatic ink checking

В настройках упражнения выберите «Почерк · автопроверка» и загрузите модель ML Kit EN_US при первом использовании. Для работы без загрузки есть «Рукописный ввод» с ручной проверкой. Выбор действует с новой тренировки. Нажмите «Далее», чтобы отправить штрихи на фоновую проверку на устройстве. После прохода проверьте несовпадения, включая записи без результата. Нажмите на верно написанные ответы, чтобы снять ошибочные отметки. Только оставшиеся отметки влияют на точность, рекорд и повторы. Полностью совпавший проход завершается автоматически.

Select Почерк · автопроверка, download the model once, then use it offline. Each Next submits one drawing for on-device recognition. Only flagged answers need review. Tap correct drawings to dismiss false flags before confirming. The timer pauses during review. Drafts retain pending drawings for replay. Completion removes the draft. For local builds run `python3 tool/install_ink.py` after generating the Android host and before building.

## Отображение рукописи

В alpha.7 после нажатия «Далее» список и таблица показывают после знака равенства миниатюру сохранённых штрихов. При показе по одному предыдущий пример с записью остаётся над полем. Во время исправлений отображаются записи текущего прохода. Миниатюра не означает, что ответ проверен. Сверка проходит после последнего задания.

Для оценки автоматического распознавания есть отдельный [Ink Lab](https://github.com/Tunyaa/brain-training-client/releases/tag/ink-lab-2). Его результаты не меняют статистику тренировки.

After Next, completed rows and cells show the actual handwritten strokes beside the equals sign. In single mode the previous answer appears above the writing pad. Corrections show only the current pass. These previews are not correctness indicators. Ink Lab remains available as a standalone experiment.

## Рукописный ввод

В настройках упражнения выберите «Рукописный ввод», вид задания и уровень. Напишите ответ пальцем или стилусом. «Очистить» стирает только текущий ввод. «Далее» фиксирует непустую запись. Сохраняются штрихи, распознавания нет.

После последнего примера сравните записи с правильными ответами. Касание отмечает ошибку, повторное касание снимает её. Листайте по пять записей. На последней странице нажмите «Подтвердить проверку». Только отмеченные номера попадут в таблицу исправлений. Повторяйте до проверки без отметок. При исправлениях отсчёт возобновляется. При завершении черновик с записями заменяется итогом в одной транзакции SQLite.

На телефоне проверьте паузу в середине числа, возврат к предыдущей странице и повторную ошибку. Для 100 ответов с двумя ошибками и одной повторной ожидаются 98% и три ошибки. Установка отдельная, данные прошлых приложений не импортируются.

## Handwriting on Android

In exercise settings, choose Рукописный ввод, a layout and a level. Write with a finger or stylus. Очистить clears the current input. Далее saves the strokes and moves on. No handwriting recognition is used. All five levels support single, list and table layouts.

After the last item, tap incorrect entries to mark them and tap again to undo. Confirm on the last page. Rewrite only marked items in the correction table and check them again. Timing resumes during corrections. The local SQLite draft retains strokes and pending marks across pauses. Completion replaces the draft with one summary, without individual answers or drawings.

Use Flutter 3.35.7 and JDK 17. Run flutter pub get, flutter analyze and flutter test. The Android workflow builds a separate preview app with a temporary signature. Previous installs keep their own history.

## Список примеров

В настройках выберите «Списком», затем уровень. Для продолжения с паузы вернитесь стрелкой назад. Активная строка выделяется зелёным. В неё попадают цифры с клавиатуры. При выборе из трёх нажмите одну из кнопок под списком. В предыдущих строках видны введённые ответы. Нажатие на другую строку не переключает задание. При исправлениях в списке остаются номера из очереди ошибок.

Для проверки на телефоне прокрутите список, нажмите на соседнюю строку и подтвердите ответ. Проверьте автоматическую прокрутку и таймер. После 60 ответов введите часть числа, поставьте на паузу и смените вид на «По одному». После отсчёта должен появиться № 61 с сохранённым вводом. Повторите в обратном порядке.

## Таблица

Откройте настройки упражнения → «Таблицей» и выберите уровень. Задания идут вниз по левому столбцу, затем вниз по правому. Новая страница открывается автоматически. Количество строк зависит от высоты экрана и сложности. На уровнях 3–5 текущее выражение дополнительно показано крупно над кнопками. Ввод доступен только в выделенной ячейке. Нажатие на другую ячейку не меняет номер.

При исправлении в таблицу попадают только ошибочные примеры. Номера исходные. В пределах прохода ячейки остаются на своих местах. Каждая новая ошибка переносит пример на следующий проход.

На телефоне проверьте переход от нижней ячейки слева к верхней справа при неверном ответе, смену страницы, возврат с паузы и повтор ошибочного номера. На пятом уровне проверьте читаемость длинных выражений и отрицательных ответов.

## Устройство приложения

- lib/hundred/generator.dart — независимая генерация ста пронумерованных заданий.
- lib/hundred/attempt.dart — очередь, проверка ответа, подсчёт ошибок, точность, итог и сравнение с рекордом.
- lib/main.dart — переходы, жизненный цикл Android, секундомер и обработка клавиатуры.
- lib/views.dart — экраны в теме «Шалфей».
- lib/storage.dart — SQLite. Во время попытки сохраняются задания, ответы, ввод, уровень и время. При завершении одна транзакция заменяет черновик итогом без отдельных ответов. Продолжить можно в день начала. При аварийном завершении между сохранениями возможно потерять до пяти секунд бездействия.
- test — проверка каталогов, арифметики, исправлений, записи SQLite, полного прохода и сворачивания.

## Случайный выбор

| Уровень | Вариантов | Правило |
|---|---:|---|
| 1 | 126 | 1–9, сложение и неотрицательная разность |
| 2 | 297 | 10–20 и 1–9, при сложении оба порядка |
| 3 | 20 390 | Три числа 1–20, оба результата неотрицательны |
| 4 | 23 856 | Два действия с приоритетом × и ÷, семь сочетаний |
| 5 | 708 138 406 | Четыре числа, три действия, одна пара скобок |

На уровнях 1–4 каталог создаётся при первом обращении. Каждая позиция получает равновероятный индекс с возвращением.

На уровне 5 сначала выбираем один из 64 порядков знаков, затем одно из пяти положений скобок с равными шансами. Дерево операций задаёт роль каждого исходного числа. Узлы подсчитывают число записей для каждого результата, исключая неточные деления и нулевые делители. Случайный номер внутри схемы однозначно восстанавливает выражение. Тест суммирует количества для 320 схем и проверяет три позиции каждой схемы без полного перебора всех записей.

## Сборка

Используется Flutter 3.35.7 и JDK 17. Запустите flutter pub get, flutter analyze и flutter test. Для локальной сборки создайте Android-оболочку командой flutter create --platforms=android --org dev.tunyaa.inkcheck --project-name brain_training --no-pub platform_host и скопируйте platform_host/android в корень. Затем выполните команды ниже. Для ярлыков Android используйте исходную сетку `assets/6.png`.

After generating the Android host, run the commands below. The Java tool builds legacy and adaptive launcher icons from the original D4 tile in `assets/6.png`.

```sh
python3 tool/install_ink.py
java -Djava.awt.headless=true tool/LauncherIcons.java android/app/src/main/res
flutter build apk --release
```

GitHub Actions собирает APK после проверок. В успешном запуске Android откройте Artifacts → brain-training-android. При первом успешном запуске в main или по тегу версии v0.1.0-alpha.28 создаётся предварительный выпуск с APK. Сборка использует временную тестовую подпись шаблона Flutter. Установка поверх сборки с другой подписью невозможна. Удаление приложения стирает локальные данные.

Для установки рядом с предыдущими версиями у alpha.28 отдельный идентификатор dev.tunyaa.home28.brain_training. В каждой версии своя история.

## Проверка на телефоне

1. Без сети выберите «Выбор из трёх» и запустите уровень 1. До конца отсчёта примеры скрыты.
2. Ответьте неверно при первом проходе. Проверьте красную подсказку и счётчик ошибок.
3. После 60 ответов сверните приложение. При возврате в тот же день продолжите с № 61.
4. Повторите ошибку при исправлении. За две ошибки в одном номере ожидаются точность 99%, если остальные ответы верны. Время исправлений входит в итог.
5. Перезапустите приложение и откройте историю. Проверьте сохранённый результат и выбор сложности.

## Расчёт стоимости килограмма / Price per kilogram

В новой стандартной программе после «100 примеров» и поиска цифр идут 10 заданий на цену килограмма. Выданная программа и пользовательский список сохраняются. В свободной тренировке выберите «Покупки» → «Расчёт стоимости килограмма». Шестерёнка открывает выбор объёма (5, 10, 20), уровня, способа ввода и отображения. Вводите целые рубли за килограмм. На трёх уровнях допуск равен ±5%, ±3% и ±1% от точной цены. При самопроверке отмечайте ответы вне показанного диапазона.

New default programs include ten price questions after arithmetic and digit search. Existing assignments and custom lists are preserved. In free practice, choose Shopping → Price per kilogram. Use the gear to select 5, 10 or 20 questions, difficulty, input and layout. Enter whole rubles per kilogram. The three levels accept ±5%, ±3% and ±1% of the exact unit price. During self-review mark answers outside the displayed inclusive range.
