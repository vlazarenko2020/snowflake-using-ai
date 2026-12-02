```text
Prompt 07 (AI_TRANSLATE)
-----------------------
Write SQL using AI_TRANSLATE to translate review_text into English for every
row in reviews where language is not 'en'. Return review_id, language,
review_text, and the translated text. Create a new file "Prompt 07 (AI_TRANSLATE).md"
and save the prompt, the output and SQLs there.
```

## Output

The query ran against `AVELTO_RENTALS.SILVER.STG_REVIEWS` and translated all **113 non-English reviews** (49 German, 36 Spanish, 28 French). Each row's `language` value is passed as the source language. Every row got a translation (no NULLs).

The translations get the meaning and tone right, so they are fine for reading and for sentiment analysis. They are **not reliable for exact names or details**:

- **Branch names get altered.** "North Valerie" becomes "North Vallee" / "North Valery" (113, 213, 366, 864, 1177). "West Kristinaside" becomes "West Kristnaside", "West Kristiansand", "West Kristianside" or "west kristina side" (172, 293, 339, 448, 562, 756, 1197, 1299). "Davidstad" becomes "Davidstow" (865). Don't join or group on branch names taken from `translated_text`; use `branch_id`.
- **Details get added that aren't in the source:** "Ford Mustang **Convertible**" (833), "Ford Escape **SUV**" (1214), "Chevy Camaro" (421).
- **Some wording drifts.** "algo de desgaste" (some wear) becomes "had some mileage on it" (347, 354, 1098). "leichte Gebrauchsspuren" (light signs of use) becomes "on the higher end of economy cars in terms of wear and tear" (348, 720) or "had some minor issues" (1095).
- **Minor formatting:** some outputs have stray spaces before punctuation ("impeccable , highly recommend it !") or lowercase branch names.

The source data only uses a handful of review templates per language, so the same sentence often comes out translated slightly differently from row to row.

The query runs AI_TRANSLATE on 113 reviews each time, so it uses Cortex credits on every run.

### All 113 translated reviews

| review_id | language | review_text | translated_text |
|---|---|---|---|
| 12 | es | La experiencia con la categoría SUV fue regular, el auto tenía algo de desgaste. | The experience with the SUV category was average, the car had some wear. |
| 34 | de | Leider war der Ferrari 488 bei Abholung nicht richtig gereinigt. West Kristinaside Branch sollte das verbessern. | Unfortunately, the Ferrari 488 was not properly cleaned when picked up. West Kristinaside Branch should improve that. |
| 59 | de | Das Auto (Honda Civic) von Davidstad Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | Davidstad Branch car (Honda Civic) was clean and the pick up was quick. Very happy! |
| 62 | de | Leider war der Honda Civic bei Abholung nicht richtig gereinigt. South Eric Branch sollte das verbessern. | Unfortunately, the Honda Civic was not properly cleaned when picked up. South Eric Branch should improve that. |
| 78 | de | Leider war der McLaren 720S bei Abholung nicht richtig gereinigt. West Robinview Branch sollte das verbessern. | Unfortunately, the McLaren 720S was not properly cleaned when picked up. West Robinview Branch should improve that. |
| 98 | de | Leider war der Mercedes C-Class bei Abholung nicht richtig gereinigt. West Robinview Branch sollte das verbessern. | Unfortunately, the Mercedes C-Class was not properly cleaned when picked up. West Robinview Branch should improve that. |
| 113 | fr | La voiture Jeep Grand Cherokee louée à North Valerie Branch était impeccable, je recommande vivement! | The Jeep Grand Cherokee we rented from the North Vallee Branch was impeccable , highly recommend it ! |
| 131 | de | Leider war der Mercedes C-Class bei Abholung nicht richtig gereinigt. Andersonshire Branch sollte das verbessern. | Unfortunately, the Mercedes C-Class was not properly cleaned when picked up. Andersonshire Branch should improve that. |
| 163 | de | Der Economy-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei South Eric Branch. | The economy car had some dings but over all a solid experience at the south eric branch . |
| 165 | de | Der Sports-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei Adamstad Branch. | The sports car had a few scratches but overall a solid experience at Adamstad branch . |
| 172 | fr | Un peu déçu par le service à West Kristinaside Branch, l'attente était longue pour récupérer la Toyota Corolla. | A bit disappointed in the service from the West Kristnaside Branch, the wait was long to get the Toyota Corolla. |
| 203 | fr | La voiture Honda Civic louée à Jordanville Branch était impeccable, je recommande vivement! | The Honda Civic car rented from the Jordanville Branch was spotless, highly recommended! |
| 209 | de | Leider war der McLaren 720S bei Abholung nicht richtig gereinigt. Suttonburgh Branch sollte das verbessern. | Unfortunately, the McLaren 720S was not properly cleaned when picked up. Suttonburgh Branch should improve that. |
| 211 | de | Das Auto (Jeep Grand Cherokee) von Andersonshire Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | The car (Jeep Grand Cherokee) from Andersonshire Branch was clean and the pick up was prompt. Very Satisfied! |
| 213 | de | Das Auto (Porsche 911) von North Valerie Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | The car (Porsche 911) from North Valery Branch was clean and the pick-up was prompt. Very Satisfied! |
| 220 | es | El coche Chevrolet Camaro de North Valerie Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The Chevrolet Camaro from North Valerie Branch was in excellent condition, I will be renting from here again! |
| 228 | fr | La voiture Honda Civic louée à Jordanville Branch était impeccable, je recommande vivement! | The Honda Civic car rented from the Jordanville Branch was spotless, highly recommended! |
| 230 | fr | La voiture Jeep Grand Cherokee louée à Davidstad Branch était impeccable, je recommande vivement! | The Jeep Grand Cherokee we rented from Davidstad Branch was impeccable, highly recommended! |
| 252 | fr | Un peu déçu par le service à Adamstad Branch, l'attente était longue pour récupérer la Toyota Corolla. | A bit disappointed in the service at the Adamstad Branch, the wait was long to get the Toyota Corolla. |
| 253 | fr | La voiture Jeep Grand Cherokee louée à Davidstad Branch était impeccable, je recommande vivement! | The Jeep Grand Cherokee we rented from Davidstad Branch was impeccable, highly recommended! |
| 258 | es | La experiencia con la categoría Economy fue regular, el auto tenía algo de desgaste. | The economy experience was fair, the car was a bit worn out. |
| 272 | fr | La voiture Mercedes C-Class louée à Suttonburgh Branch était impeccable, je recommande vivement! | The car Mercedes C-Class rented from Suttonburgh Branch was spotless, highly recommend! |
| 293 | fr | La voiture Honda Civic louée à West Kristinaside Branch était impeccable, je recommande vivement! | The Honda Civic car rental from West Kristiansand Branch was immaculate, highly recommended! |
| 302 | de | Leider war der Ferrari 488 bei Abholung nicht richtig gereinigt. West Robinview Branch sollte das verbessern. | Unfortunately, the Ferrari 488 was not properly cleaned when picked up. West Robinview Branch should improve that. |
| 338 | es | La experiencia con la categoría Economy fue regular, el auto tenía algo de desgaste. | The economy experience was fair, the car was a bit worn out. |
| 339 | fr | Un peu déçu par le service à West Kristinaside Branch, l'attente était longue pour récupérer la Nissan Altima. | A bit disappointed in the service from the West Kristnaside Branch , it took long to get the Nissan Altima . |
| 347 | es | La experiencia con la categoría Luxury fue regular, el auto tenía algo de desgaste. | Luxury experience was ok , the car had some mileage on it . |
| 348 | de | Der Economy-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei Adamstad Branch. | The economy car we had was on the higher end of economy cars in terms of wear and tear but overall a solid experience at the Adamstad branch. |
| 349 | de | Der Luxury-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei Juarezview Branch. | The luxury vehicle had some minor scuffs but overall a solid experience at the Juarezview Branch. |
| 352 | fr | Un peu déçu par le service à Davidstad Branch, l'attente était longue pour récupérer la Jeep Grand Cherokee. | A little disappointed in the service at Davidstad Branch, the wait was long to get the Jeep Grand Cherokee. |
| 354 | es | La experiencia con la categoría Luxury fue regular, el auto tenía algo de desgaste. | Luxury experience was ok , the car had some mileage on it . |
| 358 | fr | La voiture Nissan Altima louée à Adamstad Branch était impeccable, je recommande vivement! | The Nissan Altima rental from Adamstad Branch was impeccable, highly recommended! |
| 366 | de | Das Auto (Ford Escape) von North Valerie Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | The car (Ford Escape) from North Vallee Branch was clean and the pick-up was prompt. Very Satisfied! |
| 370 | de | Der Sports-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei Andersonshire Branch. | The sports car had minor signs of wear, but overall a solid experience at Andersonshire Branch. |
| 375 | fr | Un peu déçu par le service à Jordanville Branch, l'attente était longue pour récupérer la Porsche 911. | A bit disappointed in the service at the Jordanville Branch, the wait was long to pick up the Porsche 911. |
| 386 | de | Leider war der BMW 3 Series bei Abholung nicht richtig gereinigt. South Eric Branch sollte das verbessern. | Unfortunately, the BMW 3 Series was not properly cleaned when picked up. South Eric Branch should improve that. |
| 412 | de | Leider war der BMW 3 Series bei Abholung nicht richtig gereinigt. Suttonburgh Branch sollte das verbessern. | Unfortunately the BMW 3 Series was not properly cleaned at pickup. Suttonburgh Branch should improve that. |
| 417 | de | Leider war der Porsche 911 bei Abholung nicht richtig gereinigt. South Eric Branch sollte das verbessern. | Unfortunately, the Porsche 911 was not properly cleaned when picked up. South Eric Branch should improve that. |
| 421 | de | Das Auto (Chevrolet Camaro) von South Eric Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | South Eric Branch vehicle (Chevy Camaro) was clean and prompt in service. Very Satisfied! |
| 448 | de | Der SUV-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei West Kristinaside Branch. | SUV had some light wear but overall a solid experience at west kristina side branch . |
| 457 | es | El coche Nissan Altima de Davidstad Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The Nissan Altima rental from Davidstad Branch was in excellent condition, I will be renting from here again! |
| 486 | fr | La voiture Toyota Corolla louée à Jordanville Branch était impeccable, je recommande vivement! | The Toyota Corolla car rented from the Jordanville Branch was impeccable, highly recommended! |
| 494 | es | El coche Toyota Corolla de Davidstad Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The Toyota Corolla car from Davidstad Branch was in excellent condition, I will be renting from here again! |
| 496 | fr | La voiture BMW 3 Series louée à Andersonshire Branch était impeccable, je recommande vivement! | The BMW 3 Series car hired from Andersonshire Branch was spotless, highly recommended! |
| 509 | es | La experiencia con la categoría Compact fue regular, el auto tenía algo de desgaste. | The experience with the compact category was average, the car had some wear. |
| 525 | es | El coche Mercedes C-Class de Juarezview Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The Mercedes C-Class from Juarezview Branch was in excellent condition, I will be renting from here again! |
| 527 | fr | La voiture Toyota Corolla louée à Andersonshire Branch était impeccable, je recommande vivement! | The Toyota Corolla car hired from Andersonshire Branch was spotless, highly recommended! |
| 536 | es | La experiencia con la categoría Economy fue regular, el auto tenía algo de desgaste. | The economy experience was fair, the car was a bit worn out. |
| 537 | de | Leider war der Honda Civic bei Abholung nicht richtig gereinigt. Suttonburgh Branch sollte das verbessern. | Unfortunately, the Honda Civic was not properly cleaned when picked up. Suttonburgh Branch should improve that. |
| 541 | de | Leider war der Porsche 911 bei Abholung nicht richtig gereinigt. Suttonburgh Branch sollte das verbessern. | Unfortunately, the Porsche 911 was not properly cleaned when picked up. Suttonburgh Branch should improve that. |
| 555 | de | Der SUV-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei Suttonburgh Branch. | SUV had some light wear but overall a solid experience at Suttonburgh branch . |
| 562 | de | Der Sports-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei West Kristinaside Branch. | The sports car had some minor signs of wear but overall a solid experience at west kristina 's side branch . |
| 568 | es | La experiencia con la categoría Sports fue regular, el auto tenía algo de desgaste. | The experience with the Sports category was average, the car had some wear. |
| 570 | de | Leider war der Honda Civic bei Abholung nicht richtig gereinigt. West Robinview Branch sollte das verbessern. | Unfortunately, the Honda Civic was not properly cleaned when picked up. West Robinview Branch should improve that. |
| 577 | de | Das Auto (Ford Mustang) von South Eric Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | South Eric Branch vehicle (Ford Mustang) was clean and prompt in service. Very Satisfied! |
| 592 | es | La experiencia con la categoría Economy fue regular, el auto tenía algo de desgaste. | The economy experience was fair, the car was a bit worn out. |
| 607 | de | Der Sports-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei Adamstad Branch. | The sports car had a few scratches but overall a solid experience at Adamstad branch . |
| 621 | de | Leider war der Honda Civic bei Abholung nicht richtig gereinigt. Juarezview Branch sollte das verbessern. | Unfortunately, the Honda Civic was not properly cleaned when picked up. Juarezview Branch should improve on that. |
| 630 | es | La experiencia con la categoría SUV fue regular, el auto tenía algo de desgaste. | The experience with the SUV category was average, the car had some wear. |
| 654 | es | La experiencia con la categoría Economy fue regular, el auto tenía algo de desgaste. | The economy experience was fair, the car was a bit worn out. |
| 680 | es | El coche Porsche 911 de Juarezview Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The car Porsche 911 from Juarezview Branch was in excellent condition, I will rent here again! |
| 695 | de | Leider war der Jeep Grand Cherokee bei Abholung nicht richtig gereinigt. North Valerie Branch sollte das verbessern. | Unfortunately, the Jeep Grand Cherokee was not properly cleaned when picked up. North Valerie Branch should improve that. |
| 709 | es | El coche Jeep Grand Cherokee de Jordanville Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The Jeep Grand Cherokee from Jordanville Branch was in excellent condition, I will be renting from here again! |
| 720 | de | Der Economy-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei Davidstad Branch. | The economy car we had was on the higher end of economy cars in terms of wear and tear but overall a solid experience at the Davidstad branch. |
| 726 | de | Leider war der Ford Escape bei Abholung nicht richtig gereinigt. Suttonburgh Branch sollte das verbessern. | Unfortunately the Ford Escape was not properly cleaned when picked up. Suttonburgh Branch should improve that. |
| 730 | de | Der Sports-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei Juarezview Branch. | The sports car had a few scratches but overall a solid experience at the Juarezview Branch. |
| 731 | de | Leider war der Nissan Altima bei Abholung nicht richtig gereinigt. Adamstad Branch sollte das verbessern. | Unfortunately the Nissan Altima was not properly cleaned at the time of pickup. Adamstad Branch should improve on that. |
| 735 | de | Das Auto (Toyota Corolla) von Davidstad Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | The car (Toyota Corolla) from Davidstad Branch was clean and the pick up was prompt.  Highly satisfied! |
| 745 | es | El coche Honda Civic de West Robinview Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The Honda Civic car from West Robinview Branch was in excellent condition, I will be renting from here again! |
| 756 | de | Das Auto (Toyota Corolla) von West Kristinaside Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | The car (Toyota Corolla) from West Kristianside Branch was clean and the pick-up was quick. Very happy! |
| 758 | es | El coche Toyota Corolla de Juarezview Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The Toyota Corolla from Juarezview Branch was in excellent condition, I will be renting from here again! |
| 760 | es | La experiencia con la categoría Compact fue regular, el auto tenía algo de desgaste. | The experience with the compact category was average, the car had some wear. |
| 770 | es | La experiencia con la categoría Sports fue regular, el auto tenía algo de desgaste. | The experience with the Sports category was average, the car had some wear. |
| 803 | es | El coche Toyota Corolla de Davidstad Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The Toyota Corolla car from Davidstad Branch was in excellent condition, I will be renting from here again! |
| 831 | fr | La voiture Toyota Corolla louée à Davidstad Branch était impeccable, je recommande vivement! | The Toyota Corolla car hired from Davidstad Branch was spotless, highly recommended! |
| 833 | es | El coche Ford Mustang de North Valerie Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The Ford Mustang Convertible from North Valerie Branch was in excellent condition, I will be renting from here again! |
| 864 | es | El coche Ford Escape de North Valerie Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The Ford Escape from North Vallee Branch was in excellent condition, I will be renting from them again! |
| 865 | de | Der Luxury-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei Davidstad Branch. | The luxury vehicle had some minor signs of wear but overall a solid experience at Davidstow branch. |
| 866 | es | La experiencia con la categoría SUV fue regular, el auto tenía algo de desgaste. | The experience with the SUV category was average, the car had some wear. |
| 869 | es | El coche McLaren 720S de West Robinview Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The McLaren 720S from West Robinview Branch was in excellent condition, I will be renting from here again! |
| 874 | de | Der Sports-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei West Robinview Branch. | The sports car had a few scratches but overall a solid experience at west robinview branch . |
| 885 | es | La experiencia con la categoría SUV fue regular, el auto tenía algo de desgaste. | The experience with the SUV category was average, the car had some wear. |
| 911 | es | La experiencia con la categoría Compact fue regular, el auto tenía algo de desgaste. | The experience with the compact category was average, the car had some wear. |
| 988 | es | La experiencia con la categoría Sports fue regular, el auto tenía algo de desgaste. | The experience with the Sports category was average, the car had some wear. |
| 990 | de | Der SUV-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei Andersonshire Branch. | The SUV vehicle had minor signs of wear but overall a solid experience at Andersonshire Branch. |
| 1019 | es | La experiencia con la categoría Sports fue regular, el auto tenía algo de desgaste. | The experience with the Sports category was average, the car had some wear. |
| 1037 | fr | La voiture BMW 3 Series louée à South Eric Branch était impeccable, je recommande vivement! | The BMW 3 Series car rental from South Eric Branch was impeccable, highly recommended! |
| 1054 | de | Leider war der Ford Escape bei Abholung nicht richtig gereinigt. West Robinview Branch sollte das verbessern. | Unfortunately, the Ford Escape was not properly cleaned when picked up. West Robinview Branch should improve that. |
| 1068 | de | Das Auto (Toyota Corolla) von Juarezview Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | The car (Toyota Corolla) from Juarezview Branch was clean and the pick up was quick. Very Satisfied! |
| 1077 | fr | Un peu déçu par le service à Davidstad Branch, l'attente était longue pour récupérer la Chevrolet Camaro. | A bit disappointed in the service at Davidstad Branch, the wait was long to collect the Chevrolet Camaro. |
| 1079 | es | El coche McLaren 720S de Andersonshire Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The McLaren 720S from Andersonshire Branch was in excellent condition, I will be renting here again! |
| 1091 | es | El coche Toyota Corolla de North Valerie Branch estaba en excelente estado, ¡volveré a alquilar aquí! | The Toyota Corolla from North Valerie Branch was in excellent condition, I will be renting from here again! |
| 1095 | de | Der Luxury-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei West Robinview Branch. | Luxury vehicle had some minor issues but overall a solid experience at west robinview branch . |
| 1098 | es | La experiencia con la categoría Luxury fue regular, el auto tenía algo de desgaste. | Luxury experience was ok , the car had some mileage . |
| 1110 | fr | Un peu déçu par le service à West Robinview Branch, l'attente était longue pour récupérer la BMW 3 Series. | A bit disappointed in the service at West Robinview Branch, the wait was long to pick up the BMW 3 Series. |
| 1113 | de | Leider war der Ford Escape bei Abholung nicht richtig gereinigt. North Valerie Branch sollte das verbessern. | Unfortunately the Ford Escape was not properly cleaned when picked up. North Valerie Branch should improve that. |
| 1154 | es | La experiencia con la categoría Economy fue regular, el auto tenía algo de desgaste. | The economy experience was fair, the car was a bit worn out. |
| 1162 | fr | Un peu déçu par le service à Juarezview Branch, l'attente était longue pour récupérer la Ferrari 488. | A bit disappointed with the service at Juarezview Branch, the wait was long to pick up the Ferrari 488. |
| 1168 | fr | Un peu déçu par le service à South Eric Branch, l'attente était longue pour récupérer la Toyota Corolla. | A bit disappointed with the service from south Eric branch, waited long to get the Toyota Corolla. |
| 1177 | de | Der Compact-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei North Valerie Branch. | The compact car had some minor scuffs but overall a solid experience at the North Valery Branch. |
| 1197 | fr | Un peu déçu par le service à West Kristinaside Branch, l'attente était longue pour récupérer la Chevrolet Camaro. | A bit disappointed in the service at West Kristnaside Branch, the wait was long to pick up the Chevrolet Camaro. |
| 1203 | es | La experiencia con la categoría Economy fue regular, el auto tenía algo de desgaste. | The economy experience was fair, the car was a bit worn out. |
| 1214 | fr | La voiture Ford Escape louée à Adamstad Branch était impeccable, je recommande vivement! | The Ford Escape SUV we rented from the Adamstad Branch was impeccable , highly recommended! |
| 1228 | de | Der Luxury-Wagen hatte leichte Gebrauchsspuren, aber insgesamt eine solide Erfahrung bei Juarezview Branch. | The luxury vehicle had some minor scuffs but overall a solid experience at the Juarezview Branch. |
| 1237 | fr | Un peu déçu par le service à South Eric Branch, l'attente était longue pour récupérer la Honda Civic. | A bit disappointed in the service from south Eric branch , it took long to wait to get the Honda Civic . |
| 1262 | de | Leider war der Porsche 911 bei Abholung nicht richtig gereinigt. Davidstad Branch sollte das verbessern. | Unfortunately, the Porsche 911 was not properly cleaned when picked up. Davidstad Branch should improve that. |
| 1287 | es | La experiencia con la categoría SUV fue regular, el auto tenía algo de desgaste. | The experience with the SUV category was average, the car had some wear. |
| 1299 | fr | La voiture Nissan Altima louée à West Kristinaside Branch était impeccable, je recommande vivement! | The Nissan Altima rental from West Kristiansand Branch was impeccable, highly recommended! |
| 1334 | fr | Un peu déçu par le service à West Robinview Branch, l'attente était longue pour récupérer la Ford Escape. | A bit disappointed in the service from West Robinview Branch , it took long to pick up the Ford Escape. |
| 1341 | de | Das Auto (McLaren 720S) von Suttonburgh Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | The Suttonburgh Branch McLaren 720S was immaculate and the pick up was quick. Very happy! |
| 1347 | fr | La voiture McLaren 720S louée à North Valerie Branch était impeccable, je recommande vivement! | The McLaren 720S rental from North Valerie Branch was impeccable, highly recommended! |
| 1356 | de | Leider war der Ford Escape bei Abholung nicht richtig gereinigt. Davidstad Branch sollte das verbessern. | Unfortunately the Ford Escape was not properly cleaned when picked up. Davidstad Branch should improve that. |
| 1390 | de | Das Auto (McLaren 720S) von Jordanville Branch war sauber und die Abholung ging schnell. Sehr zufrieden! | The car (McLaren 720S) from jordanville branch was clean and the pick up was quick. Very happy! |

## SQL used

### 1. Translate every non-English review into English

```sql
SELECT review_id,
       language,
       review_text,
       AI_TRANSLATE(review_text, language, 'en') AS translated_text
FROM AVELTO_RENTALS.SILVER.STG_REVIEWS
WHERE language <> 'en'
ORDER BY review_id;
```

`AI_TRANSLATE(<text>, <source_language>, <target_language>)` takes language codes. The `language` column already holds codes (`de`, `es`, `fr`), so it is passed straight through as the source. Passing `''` instead would make the function detect the source language itself.

Result: 113 rows, all translated.
