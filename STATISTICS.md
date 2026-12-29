# Статистика и графики / Statistics and charts

## Русский

Сборка alpha.32 объединяет статистику с упражнениями на проценты из alpha.31. Требования взяты из ТЗ 08 для версии 1.50 и разделов 8 и 9 спецификации 1.62. Подключены все тринадцать упражнений каталога этой ветки. Зашифрованная арифметика и контрольные тесты в этой ветке пока отсутствуют.

В «Статистике» выберите режим. Сводка охватывает всю историю. Календарь открывает результаты дня. В режиме «Год» доступны двенадцать месяцев и переключение между временем и числом примеров. Чтобы открыть график за последние 30 дней, раскройте категорию и выберите упражнение. При переходе из календаря сразу выделяется нужная попытка. Стрелки помогают рассмотреть близкие точки. Золотом отмечены первые и улучшенные безошибочные рекорды. Самая быстрая попытка периода может содержать ошибки.

Существующие записи SQLite сохраняются. Новая таблица daily_plans хранит состав начатых программ по датам. Если состав старой программы неизвестен, день отмечен сиреневым, результаты входят в общие суммы и рекорды, а выполнение программы и серия за этот день не подтверждаются. При отсутствии времени окончания старая запись привязана ко времени начала с явной подписью. Календарь свободного режима использует дату завершения, ежедневного — дату программы.

Тестовый APK устанавливается отдельно. Не удаляйте предыдущую сборку с её данными. Для проверки пройдите две свободные попытки одинакового объёма, одну с ошибкой. Откройте обе через календарь, сравните графики времени и ошибок, вернитесь к карте года и перезапустите приложение. Проверьте сохранение карты и обеих попыток.

## English

Alpha.32 integrates percentages from alpha.31 and follows task 08 for version 1.50 and sections 8 and 9 of specification 1.62. All thirteen exercises in this branch participate. Coded arithmetic and control tests are absent from this branch.

Select daily or free practice for lifetime totals. Open a day from the month or rolling twelve-month heatmap, or expand a category to see the last 30 days at the latest level and volume. Calendar links select the exact attempt. Arrows step through dense points. Gold marks first and improved flawless records. The fastest time in a period includes attempts with errors.

Existing SQLite results stay intact. The daily_plans table retains started assignments by date. Lavender dates with missing legacy assignments contribute to totals and records but cannot establish full completion or streak credit. Missing legacy completion timestamps fall back to explicitly labeled start times. Free attempts use completion dates and daily attempts use assignment dates.

The preview installs separately. Keep older builds for their data. Complete two free attempts at the same volume, one with an error. Open each from the calendar, compare time and errors, return to the year map and restart. Verify both results and the calendar preference persist.

Run `flutter analyze` and `flutter test`. The statistics tests cover SQLite reopening, heat thresholds, record chronology, streak protection, calendar navigation and narrow charts.
