# MindKata · 1.20

## Программа дня

Стандартная программа включает «100 примеров», «Поиск цифр» и «Расчёт стоимости килограмма». Состав можно менять до начала, затем изменения действуют со следующего дня. После запуска порядок фиксируется в таблице shell в training.db. Результаты читаются из истории упражнений по дню программы. Повторный просмотр не создаёт записей. Свободный режим использует practice.db. Его незавершённые попытки существуют только в памяти.

Данные сохраняются при открытии существующей базы в том же Android-пакете. Тестовый пакет dev.tunyaa.kgprogram.brain_training изолирован от предыдущих APK с временной подписью.

## Подключение упражнений

1. Добавьте запись в exercises в lib/exercises.dart. Для чата 03 используйте coded-arithmetic, для 05 price-per-kg, для 06 best-buy. Появление price-per-kg заменяет временный coded-arithmetic только в новом стандартном наборе. Пользовательский выбор и уже выданный список остаются прежними.
2. Передайте заголовок, категорию, значок, подпись, историю, виджет запуска и экран настроек. Используйте переданный LocalData нужного режима. Настройки открываются без запуска. Отдельно проверяйте фиксированный объём ежедневного задания.
3. При первом показе задания после отсчёта вызовите Session.reveal. При паузе скройте задание и остановите время. Перед выходом из свободного упражнения запросите подтверждение. После сохранения паузы вызовите leave, при подтверждённом сбросе ежедневной попытки вызовите discard.
4. Сохраните результат и удалите черновик одной транзакцией. Поля результата включают start (ISO 8601), program (Session.date), free (Session.free), elapsed (миллисекунды), level, errors и при необходимости count. Обновите историю в памяти и вызовите finish один раз после успешной записи. Следующим экраном управляет оболочка.
5. Проверьте запуск в обоих режимах, восстановление, переходы и совместимость со старой базой. Запустите flutter analyze и flutter test на Flutter 3.35.7.

## Daily program

The default sequence is arithmetic, digit search and price per kilogram. Edits apply immediately until the first start, then on the next day. The shell table in training.db stores the assigned order. The summary reads exercise history by program date without writing new results. Free practice uses practice.db and keeps drafts in memory only. Existing databases remain readable within the same Android package. The separately signed preview cannot access another package’s data.

## Adding an exercise

1. Register an Exercise in lib/exercises.dart. Use coded-arithmetic for 03, price-per-kg for 05 and best-buy for 06. Price per kilogram replaces the temporary coded slot only for newly assigned defaults. Preserve explicit choices and issued programs.
2. Supply title, category, icon, subtitle, history, runner and settings. Use the supplied mode-specific LocalData. Settings must open without starting a session. Enforce daily volume in the runner.
3. Call Session.reveal on first display after countdown. Hide the task and stop timing on pause. Confirm exit from unfinished free practice. Call leave after saving a pause or discard after a confirmed daily reset.
4. Commit the result and draft removal together. Include start (ISO 8601), program (Session.date), free (Session.free), elapsed (milliseconds), level, errors and optional count. Update in-memory history and call finish exactly once after a successful write. The shell handles navigation.
5. Cover both modes, recovery, transitions and database upgrades. Run flutter analyze and flutter test with Flutter 3.35.7.
