# MindKata · Дроби / Fractions · alpha.29

## Проверка на Android

Версия 1.39, раздел 5, упражнения 4, 5, 6 и 8. В обсуждении последующие изменения относятся к статистике. Указание об отсутствии проверки почерка устарело. В расширенной серии Fraction Lab 0.3 совпали 32 из 36 записей, в том числе 9 из 9 смешанных. Это одна проверка владельца проекта. Работа интеграции на телефоне требует отдельного теста.

Пакет dev.tunyaa.fractions29.brain_training ставится рядом с предыдущими сборками. Прежняя история остаётся в них. В каталоге «Свободная тренировка» раскройте «Дроби». Шестерёнка открывает настройки. Выберите 5, 15 или 30 заданий. В редакторе ежедневной программы можно добавить каждое упражнение отдельно либо выбрать случайное из категории. Объём на день фиксирован, по 15. Стандартная программа не изменена.

1. В сокращении введите исходную дробь. Проверьте подсказку без ошибки, затем сократите до конца. Для целого результата введите число без черты. Для смешанного используйте «Цел.» или пробел, затем числитель, /, знаменатель и ✓ или Enter.
2. В сложении и умножении проверьте равносильные ответы, список и таблицу. Пропущенный и нулевой знаменатель исправляются сразу. При сравнении нажмите неверный знак, затем проверьте исходную позицию в повторе.
3. Проверьте паузу в ежедневной попытке, перезапуск, повторный отсчёт и раздельную статистику. Свободную попытку можно завершить или отменить, после закрытия она не восстанавливается.
4. Для автопроверки один раз загрузите модель из настроек упражнения. В авиарежиме пишите ответ целиком с отдельной чертой. На разборе сравните почерк с чтением. Укажите, что написано верно, что нужно переписать или что допущена математическая ошибка. Просмотр и ожидание исключены из времени. В тетради и при ручной сверке нажатием меняйте отметку до подтверждения.
5. Сверьте число ошибок и точность первого прохода в итогах. Подтверждённые ошибки повторяются до верного ответа. Опишите для обратной связи упражнение, уровень, режим ввода, условие, запись и результат.

## Android verification

Section 5 of specification 1.39 covers reduction, addition and subtraction, multiplication and division, and comparison. Fraction Lab 0.3 matched 32/36 prompts in one extended device test. This does not measure recognition in the integrated client.

Install the isolated preview alongside earlier builds. Its database starts empty. Open Free practice → Fractions and use the gear to select level, layout, input and length. Practice supports 5, 15 or 30 items. The daily editor assigns 15 per selected exercise. The default program is unchanged.

Test reduction hints, equivalent mixed numbers (space, numerator, slash, denominator, Enter), invalid denominators and repeated sign errors. Test pause and restart during a daily attempt. Download the model once before testing auto-check offline. Compare each disputed reading against the submitted ink and mark correct, rewrite or mathematical error. Paper and manual ink use reversible binary marks. Review and waiting time do not count. Verify first-pass accuracy, retries and separate practice and daily history.

## Implementation

- lib/fractions/math.dart enumerates admissible pairs and uses integer arithmetic. Operators are sampled before expressions. Reduction and comparison allow replacement. Other pools use swap removal.
- lib/fractions/state.dart stores positions independently from operands. SQLite replaces the daily draft and saves history in a single transaction. Practice drafts remain in memory. Finished results exclude strokes.
- lib/fractions/page.dart uses the shell session, countdown, drawing pad and review controls. The Android fraction method receives only strokes. Reader.java uses the segmentation from Fraction Lab without its comparison pass.
- Flutter 3.35.7. Run flutter analyze and flutter test. The Android tag workflow generates the host and verifies the APK signature, package, version, launcher and checksum.
