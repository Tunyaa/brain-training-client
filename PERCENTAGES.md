# MindKata · Проценты / Percentages · alpha.31

## Проверка на Android

Спецификация 1.62, разделы 5 и 8, ТЗ 09. Тестовая сборка dev.tunyaa.percentages31.brain_training устанавливается отдельно и использует временную подпись. Оставьте прежнее приложение на телефоне для доступа к его настройкам и истории. Между пакетами данные не копируются.

1. В «Свободной тренировке» раскройте «Проценты». У каждого из пяти упражнений свои настройки. Выберите 5, 10 или 20 примеров. В ежедневном редакторе добавьте конкретное и случайное упражнение из категории. Ежедневный объём всегда 10, стандартная программа сохранена.
2. Попробуйте все уровни. При точном результате нужно численное совпадение. Если точная запись невозможна, допускается соответственно 5%, 3% или 1% от модуля результата. При сверке показаны округлённый ответ и границы. Из трёх вариантов подходит один.
3. Для «Процентного изменения» проверьте рост с плюсом и без него, снижение с минусом. Точка и запятая равнозначны. При автоматической проверке сначала загрузите модель, затем включите авиарежим. Пишите минус отдельной чертой, разделитель между цифрами у нижней линии, без знака %. На экране разбора сравните запись и чтение. «Переписать» не добавляет ошибку.
4. Поставьте ежедневную попытку на паузу в середине ввода, перезапустите приложение и продолжите. После исправления ошибок проверьте время, уровень, объём и число ошибок в статистике нужного режима.

## Implementation and Android checks

Specification 1.62, sections 5 and 8, task 09. Keep previous builds installed for their history. The isolated test package uses a temporary signing key and starts with its own databases.

Open Free practice → Percentages. Each exercise has three levels and a separate length of 5, 10 or 20. Add fixed and random category slots in the daily editor. Daily sessions always have ten tasks. Check pause and restart during signed input, retries and separate records by level, size and mode.

The generator samples uniformly from candidate pairs, rejects invalid pairs and stores only selected tasks. Integer ticks enforce exact equality before relative tolerance. Signed intervals are reflected after rounding inward. The shared session engine stores drafts and final summaries under distinct exercise keys in the existing SQLite schema. Only daily drafts survive restart.

Run flutter analyze and flutter test. The tests enumerate all 15 domains and exercise all input and layout combinations on a narrow screen. DecimalCheck tests synthetic signs and punctuation with stub digits. For real recognition, download the model once, switch offline and compare handwriting against disputed readings. Test detached signs, decimal dots and commas, and corrections without a penalty. ML Kit receives strokes without expected answers.
