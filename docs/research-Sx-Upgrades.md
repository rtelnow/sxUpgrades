# Sx Upgrades: исследование реализуемости и план MVP

**Дата исследования:** 17 июля 2026 года  
**Целевая игра MVP:** World of Warcraft: The Burning Crusade Classic Anniversary 2.5.6  
**Ограничения:** только внутриигровой аддон, бюджет $0, первая версия за 3–5 дней

![Макет главного окна](../design/sx-upgrades-main-window.png)

## Как читать выводы

- **Подтверждено** — проверено в актуальном интерфейсе, исходном коде или прямом источнике.
- **Вывод** — техническое решение, следующее из подтверждённых фактов.
- **Не подтверждено** — разумное предположение, на которое нельзя опираться как на контракт.

Источники проверены 17.07.2026, если рядом не указана другая дата. Исследование лицензий — инженерная оценка, а не юридическая консультация.

## 1. Краткий ответ

**Да, бесплатный MVP сделать можно.** За 3–5 плотных дней реалистично получить аддон, который:

1. принимает официальный JSON-экспорт Sixty Upgrades через вставку текста;
2. хранит несколько списков для разных персонажей;
3. помечает предметы в стандартных игровых подсказках и перечисляет все списки, куда они входят;
4. показывает окно по приложенному макету с предметами, рейдами и боссами;
5. использует локальную базу источников и не требует сайта, сервера, подписки или API-ключа.

Главное ограничение: официальный экспорт Sixty Upgrades содержит предметы, слоты, камни и чары, но **не содержит босса-источника для каждого предмета**. Для правой панели макета нужна отдельная локальная база добычи.

### Рекомендуемое решение

- **Импорт:** официальный `More Actions → Export → Copy to Clipboard`, затем вставка JSON в окно аддона.
- **Код:** новый небольшой аддон, а не модификация крупного существующего проекта.
- **Источники добычи:** генерируемый компактный индекс `itemID → рейд/босс`, подготовленный из актуального AtlasLoot TBC 2026.
- **Лицензия проекта:** GPL-2.0, если данные AtlasLoot включаются в дистрибутив. Это наиболее прямой способ соблюсти GPL AtlasLoot.
- **Архитектура:** независимые модули импорта, профилей, подсказок, UI и версионированных пакетов данных. Это позволит позже добавить Classic/SoD/WotLK/Cataclysm без переписывания ядра.

### Что не стоит делать

- Не вызывать внутренний GraphQL Sixty Upgrades из аддона.
- Не строить MVP на публичной ссылке Sixty Upgrades: игровой Lua не умеет делать HTTP-запросы.
- Не копировать данные Wowhead или Sixty Upgrades в дистрибутив без разрешения.
- Не делать AtlasLoot обязательной зависимостью: его внутренний интерфейс не является стабильным публичным API.
- Не включать точную проверку всех камней/чар и синхронизацию между игроками в первые три дня.

## 2. Что реально экспортирует Sixty Upgrades

### Проверенный пользовательский путь

В актуальном TBC-интерфейсе [Sixty Upgrades](https://sixtyupgrades.com/tbc/) у набора есть меню `More Actions → Export`. Диалог `EXPORT SET` показывает JSON и кнопки:

- `Copy to Clipboard`;
- `Download`;
- опциональные флажки `Buffs` и `Talents`.

Это **официальный ручной экспорт**, и именно его следует поддержать в MVP.

### Обезличенный пример реального payload

Ниже сохранена структура проверенного экспорта, но имена персонажа, предметов и публичный идентификатор заменены:

```json
{
  "name": "Phase 3",
  "phase": 3,
  "links": {
    "set": "https://sixtyupgrades.com/tbc/set/<public-id>",
    "talents": "<optional-url>"
  },
  "character": {
    "name": "<character>",
    "level": 70,
    "gameClass": "<CLASS>",
    "race": "<RACE>",
    "faction": "<FACTION>"
  },
  "items": [
    {
      "name": "<item>",
      "id": 30125,
      "slot": "HEAD",
      "enchant": {
        "name": "<enchant>",
        "id": 3002,
        "itemId": 29191
      },
      "gems": [
        { "name": "<gem>", "id": 24056 },
        { "name": "<gem>", "id": 25896 }
      ]
    }
  ],
  "wishlist": [
    { "name": "<item>", "id": 30000, "type": "ITEM" }
  ],
  "exportOptions": {
    "buffs": true,
    "talents": true
  }
}
```

В полном документе также могут находиться `consumables`, `buffs`, `talents`, `points` и `stats`. Для Sx Upgrades они не нужны.

`items` и `wishlist` следует трактовать по-разному. `items` — собранный целевой комплект по слотам и именно он входит в знаменатель прогресса BiS. `wishlist` — дополнительные кандидаты без гарантированной позиции в комплекте. В MVP его лучше импортировать только по отдельному флажку «добавить wishlist как альтернативы», чтобы прогресс не стал, например, `12/43` вместо `12/17`.

### Покрытие нужных данных

| Поле | В официальном экспорте | Использование в Sx Upgrades |
|---|---:|---|
| Название набора | Да | Название списка |
| Фаза | Да | Фильтр и подпись |
| Класс, раса, фракция, уровень | Да | Проверка профиля и будущая фильтрация |
| `itemID` | Да | Главный стабильный ключ |
| Слот | Да | Левая колонка и расчёт прогресса |
| Камни | Да, `name` + `id` | Сохранить в MVP, проверять в 1.1 |
| Чара | Да, `name`, `id`, иногда `itemId` | Сохранить в MVP, проверять в 1.1 |
| Wishlist | Да | Можно импортировать отдельным списком или как альтернативы |
| Публичная ссылка | Иногда | Только как метаданные; аддон открыть/загрузить её не сможет |
| Босс/рейд предмета | **Нет** | Нужна внешняя локальная база |
| Получен ли предмет | В проверенном ручном экспорте нет | Вычислять в игре или отмечать вручную |

### Публичные ссылки

**Подтверждено:** публичные наборы доступны по адресу вида `https://sixtyupgrades.com/tbc/set/<publicId>` и могут открываться без входа. Пример индексируемого [публичного TBC-набора](https://sixtyupgrades.com/tbc/set/ckBCqt75HcAk3ZYGGXgUEy) подтверждает сам маршрут.

**Вывод:** публичная ссылка полезна человеку и внешнему приложению, но ничего не даёт чистому аддону — Lua внутри WoW не может загрузить URL.

## 3. API, внутренние endpoints и границы допустимого

### Четыре разных понятия

| Механизм | Статус | Что обнаружено | Решение для MVP |
|---|---|---|---|
| Документированный публичный API | **Не найден** | На сайте и в поиске не найдена публичная документация, схема, ключи или SLA | Не считать существующим контрактом |
| Внутренний endpoint сайта | **Подтверждён** | `POST https://api.sixtyupgrades.com/tbc/graphql` и аналогичный `/classic/graphql` | Не использовать в продукте |
| Официальный ручной экспорт | **Подтверждён** | JSON, Copy, Download, Buffs/Talents | Основной импорт |
| Получение набора по public ID напрямую | **Не подтверждено как API** | Веб-страница умеет показать public set, но контракт GraphQL не опубликован | Не закладывать в архитектуру |

При пассивном просмотре сетевых запросов сайта были видны операции `listCharacters`, `getCharacter`, `getSetFull`, `getItems` и `getTalentData`. Внутренняя модель набора содержит `itemIds`, `enchantIds`, `gemIds`, `wishlistIds` и отметки приобретения; подробные данные предмета содержат объект `source` с первичным и вторичным источником. Это объясняет, почему сам сайт может группировать вещи по источникам.

Однако это **не делает endpoint публичным API**:

- операции аккаунта работают в контексте авторизации AWS Cognito;
- схема и правила авторизации не документированы;
- названия операций и поля могут измениться без предупреждения;
- игровой аддон всё равно не может вызвать HTTPS;
- [условия использования Sixty Upgrades](https://sixtyupgrades.com/tbc/terms) дают ограниченную лицензию на личный некоммерческий просмотр и запрещают, среди прочего, копирование/изменение материалов, reverse engineering и зеркалирование.

**Рекомендация:** до публичного релиза попросить автора Sixty Upgrades письменно подтвердить, что он не возражает против локального импорта JSON, инициированного пользователем. Называть функцию «Совместимо с экспортом Sixty Upgrades», не создавать впечатление официального партнёрства и не включать их базу или код.

## 4. Почему аддон не может сам скачать билд

WoW запускает Lua в ограниченной среде. У аддона нет обычных `HTTP`, сокетов, `io.open` или произвольного доступа к файлам. Данные на диск попадают только через контролируемый механизм SavedVariables. Это также подтверждается обсуждением среды аддонов на [официальном форуме Blizzard](https://us.forums.blizzard.com/en/wow/t/documentation-for-addons/415658): урезанный Lua не имеет доступа к вебу и внешним библиотекам.

Blizzard Game Data API — другой продукт: его вызывает сайт или сервер с OAuth, а не Lua-аддон. Такой сервер нарушил бы ограничения данного MVP.

Удобный полностью внутриигровой поток:

```text
Sixty Upgrades → Export → Copy to Clipboard
                         ↓ Ctrl+V
Sx Upgrades → Импорт → Проверка → Создать/обновить список
```

Аддон не читает системный буфер сам: пользователь ставит курсор в многострочное поле и нажимает Ctrl+V. Кнопка `Download` менее удобна, потому что WoW не сможет открыть скачанный JSON; его всё равно придётся открыть снаружи и скопировать.

## 5. Варианты импорта

| Вариант | Удобство | Надёжность | Риски | Сложность | Вердикт |
|---|---|---|---|---:|---|
| Вставка официального JSON | Высокое: Copy → Ctrl+V | Высокая при версионированном адаптере | Изменение схемы | Низкая | **Основной** |
| Скачанный JSON, затем копирование текста | Среднее | То же, что выше | Лишний шаг; аддон файл не читает | Низкая | Документировать как запасной UX |
| Простой список `itemID`/item links | Среднее-низкое | Очень высокая | Нет слотов, фазы, камней и чар | Очень низкая | **Аварийный резерв** |
| Публичная ссылка Sixty | Кажется удобным | Неприменимо внутри WoW | Нет HTTP; нет API-контракта | Высокая/невозможна | Не делать |
| Внутренний GraphQL | Для пользователя высокое | Низкая | Авторизация, ToS, изменение схемы, нет HTTP | Очень высокая | Не делать |
| Правка SavedVariables вручную | Низкое | Низкая | WoW перезапишет файл; ошибки Lua | Низкая | Не предлагать обычному игроку |

Резервный формат можно сделать таким:

```text
30125, 30000, item:28770, |cffa335ee|Hitem:28771::::::::|h[...]|h|r
```

Он сохранит хотя бы принадлежность к списку, когда Sixty изменит JSON. Слоты и названия затем можно получить из игрового кэша.

## 6. Актуальная совместимость TBC Anniversary

### Клиент и Interface

17.07.2026 целевая ветка — **2.5.6**, номер TOC `## Interface: 20506`. Blizzard подтвердил переход Anniversary с 2.5.5 на 2.5.6 и предупредил авторов о UI-изменениях в [User Interface Updates in Classic](https://us.forums.blizzard.com/en/wow/t/user-interface-updates-in-classic/2325408). Тот же номер используется в актуальном релизе [AtlasLoot TBC Anniversary 1.3.3](https://www.curseforge.com/wow/addons/atlasloot-tbc-2026-anniversary/files/8396183).

Минимальный TOC:

```toc
## Interface: 20506
## Title: Sx Upgrades
## Notes: Import gear plans and show them in item tooltips
## Version: 0.1.0
## Author: Roman
## SavedVariables: SxUpgradesDB
## SavedVariablesPerCharacter: SxUpgradesCharDB

Libs\json.lua
Core\Init.lua
Core\DB.lua
Core\Profiles.lua
Import\Sixty.lua
Data\TBC\Sources.lua
Tooltip\Tooltip.lua
UI\MainWindow.lua
UI\ImportDialog.lua
```

### Предметы и игровые подсказки

- `GameTooltip:SetHyperlink("item:<id>")` показывает стандартную игровую подсказку: [GameTooltip:SetHyperlink](https://warcraft.wiki.gg/wiki/API_GameTooltip_SetHyperlink).
- `tooltip:GetItem()` возвращает ссылку предмета, из которой можно извлечь `itemID`.
- Формат item link содержит `itemID`, `enchantID` и до четырёх `gemID`: [ItemLink](https://warcraft.wiki.gg/wiki/Item_link).
- `C_Item.GetItemInfo(itemID)` возвращает имя, ссылку, качество, иконку и другие поля, но может вернуть `nil`, пока предмет не закэширован.
- Сигнатура полей описана в [C_Item.GetItemInfo](https://warcraft.wiki.gg/wiki/API_C_Item.GetItemInfo).
- `C_Item.RequestLoadItemDataByID(itemID)` запрашивает данные и вызывает `ITEM_DATA_LOAD_RESULT`: [C_Item.RequestLoadItemData](https://warcraft.wiki.gg/wiki/API_C_Item.RequestLoadItemData).

Актуальный AtlasLoot 2.5.6 был дополнительно проверен по исходникам из релизного архива: он цепляет `GameTooltip`, `ItemRefTooltip`, `ShoppingTooltip1/2` через `HookScript("OnTooltipSetItem", ...)`. Значит, этот классический обработчик реально работает в текущем Anniversary, даже если в Retail основной путь уже другой.

Безопасный шаблон Sx Upgrades:

```lua
local TOOLTIP_NAMES = {
    "GameTooltip",
    "ItemRefTooltip",
    "ShoppingTooltip1",
    "ShoppingTooltip2",
}

local function OnTooltipSetItem(tooltip)
    if tooltip.IsForbidden and tooltip:IsForbidden() then return end

    local _, link = tooltip:GetItem()
    local itemID = link and tonumber(link:match("item:(%d+)"))
    if not itemID then return end

    if tooltip.__sxRenderedLink == link then return end
    local memberships = SxUpgrades.Index:GetListsForItem(itemID)
    if not memberships or #memberships == 0 then return end

    tooltip.__sxRenderedLink = link
    tooltip:AddLine(" ")
    tooltip:AddLine("Sx Upgrades", 0.94, 0.72, 0.24)
    for _, membership in ipairs(memberships) do
        tooltip:AddLine("• " .. membership.listName, 0.85, 0.85, 0.85)
    end
    tooltip:Show()
end

local function HookTooltip(tooltip)
    if not tooltip or not tooltip.HookScript then return end
    tooltip:HookScript("OnTooltipSetItem", OnTooltipSetItem)
    tooltip:HookScript("OnTooltipCleared", function(self)
        self.__sxRenderedLink = nil
    end)
end

for _, name in ipairs(TOOLTIP_NAMES) do
    HookTooltip(_G[name])
end
```

Правила совместимости:

- только `HookScript`, никогда не заменять чужой `SetScript`;
- только добавлять строки, не делать `ClearLines` и не переписывать существующие FontString;
- хранить флаг от повторной отрисовки;
- проверять `IsForbidden`;
- иметь настройку полного отключения tooltip-модуля;
- тестировать вместе с Pawn, AtlasLoot и BiS-Tooltip.

### Наведение и клики в окне

```lua
row:SetScript("OnEnter", function(self)
    GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
    GameTooltip:SetHyperlink("item:" .. self.itemID)
end)

row:SetScript("OnLeave", function()
    GameTooltip:Hide()
end)

row:SetScript("OnClick", function(self)
    local _, link = C_Item.GetItemInfo(self.itemID)
    if link and IsModifiedClick("CHATLINK") then
        ChatEdit_InsertLink(link)
    end
end)
```

Эти кнопки не выполняют боевые действия и не должны быть `SecureActionButton`. UI следует делать информационным: не экипировать предметы и не вызывать защищённые действия автоматически. Тогда combat lockdown почти не влияет на MVP.

### SavedVariables

`## SavedVariables` хранит общие данные аккаунта, а `## SavedVariablesPerCharacter` — привязку текущего персонажа и его UI-состояние. Формат TOC и область переменных описаны в [TOC format](https://warcraft.wiki.gg/wiki/TOC_format).

Важно: WoW записывает SavedVariables при выходе из мира или `/reload`. Это не база реального времени и не канал обмена с браузером.

## 7. Источники предметов и боссов

### Сравнение вариантов

| Источник | Полнота | Примерный размер | Другие версии | Обновления | Лицензия/условия | Зависимость | MVP |
|---|---|---:|---|---|---|---|---|
| Экспорт Sixty | Только выбранные вещи; без боссов | Килобайты на список | Да | Вместе с сайтом | Условия Sixty | Нет | Недостаточно |
| Встроенный индекс из AtlasLoot TBC | Высокая для TBC данжей/рейдов; есть боссы и токены | Около 0,1–0,3 МБ после нормализации | Есть отдельные пакеты | Обновлять с фазами | **GPL-2.0** | Нет | **Лучший вариант** |
| Необязательная интеграция с установленным AtlasLoot | Высокая, если версия совместима | Почти 0 в Sx | Зависит от AtlasLoot | Автоматически с AtlasLoot | GPL-2.0; внутренний API нестабилен | Да | Резерв/позже |
| WoW Lua API | Метаданные предмета, но не полный drop table | 0 | Да | Blizzard | Разрешённый API | Нет | Не решает задачу |
| Blizzard Web API | Не даёт удобного полного boss→loot для этого MVP | Серверная БД | Несколько | Blizzard | OAuth и API terms | Нужен сервер | Не подходит |
| Wowhead | Богатые данные | Большая БД | Да | Часто | Нельзя считать данные свободными; scraping рискован | ETL/сервер | Не использовать без разрешения |
| Внутренний GraphQL Sixty | Сайт имеет подробный `source` | 0 локально | Несколько | Без гарантий | Недокументирован, ToS, авторизация | HTTP | Не использовать |
| Ручная собственная таблица | Ровно то, что внесено | Малая | Только вручную | Дорогая поддержка | Собственные данные должны иметь происхождение | Нет | Только для исправлений |

### Почему AtlasLoot подходит

Актуальный [AtlasLoot TBC 2026 Anniversary](https://www.curseforge.com/wow/addons/atlasloot-tbc-2026-anniversary) поддерживает 2.5.6, обновлён 08.07.2026, включает phase 3 и распространяется под GPLv2. Оригинальный [репозиторий AtlasLootClassic](https://github.com/Hoizame/AtlasLootClassic) также GPL-2.0 и явно содержит таблицы подземелий/рейдов, источники и систему избранного.

При проверке релизного архива:

- весь zip — 1,62 МБ;
- `data-tbc.lua` — 177 437 байт;
- `source-tbc.lua` — 128 906 байт;
- `data["Karazhan"]` содержит боссов с `npcID` и списками `itemID`;
- `source-tbc.lua` содержит компактный `ItemData` и идентификаторы инстансов.

Sx Upgrades не нужен весь AtlasLoot. Сборочный скрипт может сформировать только:

```lua
SxSourcesTBC = {
    dataVersion = 20260708,
    instances = {
        KARA = {
            nameKey = "INSTANCE_KARAZHAN",
            bosses = {
                ATTUMEN = {
                    nameKey = "BOSS_ATTUMEN",
                    npcID = 16152,
                    items = { 28477, 28507, 28508 }
                }
            }
        }
    },
    byItem = {
        [28477] = { { instance = "KARA", boss = "ATTUMEN" } }
    }
}
```

### Лицензионная развилка

1. **Самый простой путь:** Sx Upgrades и производный индекс выпускаются под GPL-2.0, в архиве есть `LICENSE`, авторство и ссылка на AtlasLoot, а генератор данных опубликован.
2. **Если нужна MIT-лицензия Sx:** не копировать GPL-данные. Сделать AtlasLoot необязательной зависимостью и адаптер, получающий данные во время игры. Это технически более хрупко, а точные границы производной работы лучше отдельно проверить.

Для бесплатного общественного аддона первый путь проще и честнее.

### Особые случаи источников

Нельзя считать, что каждый желаемый предмет падает непосредственно с босса:

- tier-награда может покупаться за токен, падающий с босса;
- предмет может создаваться профессией;
- источником может быть репутация, квест, PvP или продавец;
- у предмета может быть несколько источников;
- Anniversary меняет фазы и отдельные item ID.

Поэтому модель должна хранить массив `sources`, тип источника и при необходимости `tokenItemID`. Неизвестный источник показывается как «Источник не найден», а не приписывается случайному боссу.

## 8. Анализ существующих решений

Знаки в таблице: `Да` — заявленная функция, `Частично` — похожая, но не та же задача, `Нет` — не заявлена/не обнаружена.

| Решение | Версии | Tooltip | Несколько списков | Источники | Внешний импорт | UI и активность | Лицензия | Что можно использовать |
|---|---|---:|---:|---:|---|---|---|---|
| [AtlasLoot TBC 2026](https://www.curseforge.com/wow/addons/atlasloot-tbc-2026-anniversary) | TBC 2.5.6, Era | Да | Да, favourites/profiles | Да | Свой `i:id`, не Sixty | UI старого типа; релиз 08.07.2026 | GPL-2.0 | База и идеи при GPL-совместимости |
| [Pawn](https://www.curseforge.com/wow/addons/pawn) | Retail, MoP, Era, TBC | Да | Несколько весов, не wishlist | Нет | Импорт весов, не билда | Зрелый UI; TBC-релиз 12.07.2026 | Custom | Только паттерны/идеи без копирования |
| [BiS-Tooltip](https://www.curseforge.com/wow/addons/bis-tooltip) | MoP; старый TBC 2.5.4 | Да | Нет пользовательских списков | Частично | Нет | Проект активен, но TBC-файл от 15.05.2022 | MIT | Tooltip-паттерны, но TBC-код устарел |
| [WoWSims + Exporter](https://github.com/wowsims/exporter) | Несколько Classic-версий | Нет персонального wishlist-tooltip | Конфигурации на сайте | На сайте | **Сайт умеет импорт Sixty**; аддон экспортирует из игры | Активен; exporter v3.2.2 от 03.06.2026 | MIT | Проверка формата и идеи адаптеров; не готовый аддон |
| [BiSGearCheck](https://www.curseforge.com/wow/addons/bisgearcheck) | TBC 2.5.5 | Да | Да | Да | Не обнаружен Sixty import | Современный функциональный конкурент; 3.10.1 от 10.06.2026 | All Rights Reserved | Только идеи; код/данные не копировать |
| [Gear Planner](https://www.curseforge.com/wow/addons/gear-planner) | TBC 2.5.6 | Не заявлен | Один wishlist; свой import/export | Да | Своя строка, не Sixty | Новый; 1.03.2 от 08.07.2026 | All Rights Reserved | Только идеи |
| [ThatsMyBis Wishlist Viewer](https://www.curseforge.com/wow/addons/thatsmybis-whishlist-viewer) | TBC 2.5.5 | Да | Ростеры/списки игроков | Да, из CSV | Да, но только ThatsMyBis | Практичный importer; 1.0.4 от 26.04.2026 | MIT | Хороший референс CSV/import UI и boss grouping |
| [BiS Tracker Classic](https://www.curseforge.com/wow/addons/bis-tracker) | Era и старый Classic TBC | Не основной акцент | Custom sets | Да | Собственный import | Последнее обновление 21.11.2024 | All Rights Reserved | Не база для нового TBC 2.5.6 |

### Ответ на главный вопрос

На 17.07.2026 **не найден поддерживаемый TBC Anniversary-аддон, который импортирует именно официальный экспорт Sixty Upgrades**. WoWSims умеет принять этот экспорт на сайте, но не переносит желаемый билд обратно в игровой tooltip. ThatsMyBis Viewer доказывает жизнеспособность похожего copy/paste-потока, но использует другой CSV и ориентирован на loot council.

BiSGearCheck уже закрывает большую часть общих wishlist-задач, но имеет встроенные/кураторские BiS-источники, не переносит точный пользовательский набор Sixty и распространяется как All Rights Reserved. Расширять его без разрешения нельзя.

## 9. Рекомендуемая архитектура

```mermaid
flowchart LR
    SU["Sixty Upgrades<br/>официальный JSON Export"] -->|"Ctrl+V"| IM["Import Adapter<br/>Sixty schema"]
    IM --> VA["Validator + Normalizer"]
    VA --> DB["SavedVariables<br/>Profiles / Lists / Entries"]
    SD["Versioned Source Pack<br/>TBC item → boss"] --> IX["Runtime Indexes"]
    DB --> IX
    IX --> TT["Tooltip Module"]
    IX --> UI["Modern Main Window"]
    GI["WoW Item API + Cache"] --> TT
    GI --> UI
    INV["Equipped gear + bags"] --> PR["Acquired / Progress"]
    DB --> PR
    PR --> TT
    PR --> UI
```

### Принцип модулей

- **Import Adapter** знает внешний JSON, но не UI и не SavedVariables.
- **Normalizer** превращает любую поддерживаемую схему в собственный стабильный формат.
- **DB/Migrations** обновляет внутренний формат по версиям, не трогая исходный импорт.
- **Index** строит в памяти быстрые карты `itemID → все списки` и `itemID → источники`.
- **Tooltip** только читает индекс; он не парсит JSON при каждом наведении.
- **UI** отображает состояние и отправляет команды ядру.
- **Data Pack** заменяем по версии игры.
- **Game Adapter** скрывает отличия API Classic/TBC/WotLK/Cata.

### Структура файлов

```text
SxUpgrades/
├─ SxUpgrades.toc
├─ LICENSE
├─ README.md
├─ Core/
│  ├─ Init.lua
│  ├─ Events.lua
│  ├─ DB.lua
│  ├─ Migrations.lua
│  ├─ Profiles.lua
│  ├─ Index.lua
│  └─ GameAdapter.lua
├─ Import/
│  ├─ Json.lua
│  ├─ Sixty.lua
│  ├─ ItemList.lua
│  └─ Validate.lua
├─ Data/
│  └─ TBC/
│     ├─ Sources.lua
│     ├─ Instances.lua
│     └─ Metadata.lua
├─ Tooltip/
│  ├─ Hook.lua
│  └─ EnhancementCheck.lua
├─ UI/
│  ├─ Theme.lua
│  ├─ Widgets.lua
│  ├─ MainWindow.lua
│  ├─ ImportDialog.lua
│  └─ Settings.lua
├─ Locale/
│  ├─ enUS.lua
│  └─ ruRU.lua
└─ tools/
   └─ generate_sources.md
```

Для MVP некоторые модули можно объединить и удержать собственный код примерно в диапазоне **1 200–1 800 строк Lua**, не считая JSON-декодера и генерируемых данных.

## 10. Внутренняя схема данных

### Почему список entries, а не таблица по itemID

Один и тот же предмет может:

- входить в несколько списков;
- встречаться в двух позициях колец/аксессуаров;
- иметь разные желаемые камни/чары в разных билдах.

Поэтому `itemID` — индекс поиска, но не уникальный идентификатор требования. У каждого требования есть свой `entryId`.

### Пример SavedVariables

```lua
SxUpgradesDB = {
    schemaVersion = 3,
    addonVersion = "0.1.0",
    sourceData = {
        game = "TBC",
        version = 20260708,
        provenance = "AtlasLoot TBC Anniversary 1.3.3",
    },
    settings = {
        tooltipEnabled = true,
        showEnhancementWarnings = true,
        localeFallback = "enUS",
    },
    profiles = {
        ["Player-0000-00000001"] = {
            id = "Player-0000-00000001",
            displayName = "Character-Realm",
            game = "TBC",
            class = "SHAMAN",
            faction = "Horde",
            activeListId = "list-main-p3",
            lists = {
                ["list-main-p3"] = {
                    id = "list-main-p3",
                    name = "Main BiS",
                    kind = "MAIN",
                    phase = 3,
                    enabled = true,
                    color = { 0.95, 0.72, 0.22 },
                    import = {
                        provider = "sixtyupgrades",
                        adapterVersion = 1,
                        importedAt = 1784311200,
                        externalName = "Phase 3",
                        publicUrl = "https://sixtyupgrades.com/tbc/set/<id>",
                        fingerprint = "<stable-hash>",
                    },
                    entries = {
                        {
                            entryId = "HEAD:1",
                            itemID = 30125,
                            slot = "HEAD",
                            order = 1,
                            enchant = {
                                enchantID = 3002,
                                itemID = 29191,
                                importedName = "<enchant>",
                            },
                            gems = {
                                { itemID = 24056, importedName = "<gem>" },
                                { itemID = 25896, importedName = "<gem>" },
                            },
                            acquisition = {
                                state = "MISSING", -- MISSING / OWNED / MANUAL
                                manual = false,
                            },
                        },
                    },
                },
            },
        },
    },
}

SxUpgradesCharDB = {
    activeProfileId = "Player-0000-00000001",
    ui = {
        point = "CENTER",
        relativePoint = "CENTER",
        x = 0,
        y = 0,
        scale = 1.0,
        selectedPanel = "GEAR",
    },
}
```

### Индексы только в памяти

Их дешевле пересобрать при входе, импорте или изменении списка, чем дублировать в SavedVariables:

```lua
RuntimeIndex = {
    itemToEntries = {
        [30125] = {
            { profileId = "...", listId = "list-main-p3", entryId = "HEAD:1" },
            { profileId = "...", listId = "list-pvp", entryId = "HEAD:1" },
        },
    },
    bossNeeds = {
        KARA = {
            MALCHEZAAR = { count = 2, entries = { "HEAD:1", "FINGER:2" } },
        },
    },
}
```

### Импорт и валидация

Для JSON подходит [rxi/json.lua](https://github.com/rxi/json.lua): около 9 КБ, чистый Lua, совместим с Lua 5.1 и распространяется под MIT.

```lua
function SxImportSixty(text)
    if type(text) ~= "string" or #text > 250000 then
        return nil, "IMPORT_TOO_LARGE"
    end

    local ok, doc = pcall(SxJSON.decode, text)
    if not ok or type(doc) ~= "table" then
        return nil, "INVALID_JSON"
    end
    if type(doc.items) ~= "table" then
        return nil, "UNSUPPORTED_SCHEMA"
    end

    local normalized = {
        adapterVersion = 1,
        name = tostring(doc.name or "Imported set"),
        phase = tonumber(doc.phase),
        entries = {},
    }

    local slotCount = {}
    for _, item in ipairs(doc.items) do
        local itemID = tonumber(item.id)
        local slot = SxNormalizeSlot(item.slot)
        if itemID and itemID > 0 and slot then
            slotCount[slot] = (slotCount[slot] or 0) + 1
            normalized.entries[#normalized.entries + 1] = {
                entryId = slot .. ":" .. slotCount[slot],
                itemID = itemID,
                slot = slot,
                enchant = SxNormalizeEnchant(item.enchant),
                gems = SxNormalizeGems(item.gems),
            }
        end
    end

    if #normalized.entries == 0 then
        return nil, "NO_VALID_ITEMS"
    end
    return normalized
end
```

Обязательные проверки:

- предел длины вставки;
- `pcall` вокруг декодера;
- только известные поля и слоты;
- все ID через `tonumber`, положительные целые;
- защита от слишком глубокой/большой структуры в JSON-декодере;
- предупреждение, если класс/версия экспорта не совпадает с профилем;
- предварительный экран «будет создано N предметов, M камней, K чар»;
- импорт в новую копию, затем атомарная замена старого списка;
- исходный текст не сохранять постоянно — он может содержать имя персонажа и лишние данные.

### Миграции

Каждый запуск выполняет цепочку `1 → 2 → 3`, а не пытается сразу преобразовать любую старую схему. Перед миграцией в памяти делается копия изменяемого профиля. При ошибке старая таблица остаётся доступной и аддон показывает сообщение, а не стирает данные.

## 11. Проверка камней и чар

Item link имеет начало:

```text
item:itemID:enchantID:gemID1:gemID2:gemID3:gemID4:...
```

Это позволяет сравнить желаемое состояние с:

- экипированным предметом через `GetInventoryItemLink("player", slotID)`;
- вещью в сумке через `C_Container.GetContainerItemLink(bag, slot)`;
- конкретной ссылкой, над которой сейчас находится курсор.

Алгоритм:

1. Найти принадлежащие активным спискам entries с тем же `itemID`.
2. Если tooltip показывает обычную ссылку без улучшений (например, у продавца), писать «Для списка Main BiS: чара X, камни A/B», но не утверждать, что они отсутствуют.
3. Если это реальная вещь из сумки/экипировки, извлечь `enchantID` и `gemID1..4`.
4. Сравнить с конкретным entry выбранного списка.
5. Показать зелёное «готово» или жёлтые строки «Нужна чара …», «Заменить камень …».

Ограничения:

- временные улучшения оружия не входят в item link;
- у одного itemID могут быть разные требования в двух списках;
- у предмета продавца нет состояния конкретной принадлежащей игроку копии;
- для двух одинаковых вещей нужен учёт количества, а не простое `hasItem = true`;
- точное соответствие socket order следует тестировать на реальном экспорте; безопасный MVP хранит исходный порядок и не переставляет камни.

**План:** импортировать и сохранять gems/enchant уже в 0.1, показывать рекомендацию в строке предмета; полную проверку принадлежащих вещей выпустить в 1.1.

## 12. Карта интерфейса по макету

### Реалистичные WoW-компоненты

| Область макета | Реализация |
|---|---|
| Основная тёмная карточка | `CreateFrame("Frame", ..., BackdropTemplate)` с fallback, 1×1 цветные текстуры и 9-slice граница |
| Верхний профиль | Кастомная кнопка-dropdown; для быстрого MVP допустим `UIDropDownMenuTemplate` |
| Phase 3 | Небольшая кнопка/label; фаза берётся из активного списка |
| Import / Settings | `UIPanelButtonTemplate` или кастомные Button с текстурами состояний |
| Чипы Main BiS / Offspec / PvP | Пул Button; цветная точка, active/hover фон, возможность включать несколько |
| Левая колонка слотов | `ScrollFrame` + переиспользуемые строки; иконки слотов из встроенных текстур |
| Центральные item rows | Button с `C_Item.GetItemInfo`, quality-color, membership dots, раскрытие gems/enchant |
| Правая колонка рейдов | Accordion из Button + ScrollFrame; серый/жёлтый статус и count |
| Предмет у босса | Item Button; `OnEnter` стандартный `GameTooltip`, Shift-click — ссылка в чат |
| Нижний прогресс | `StatusBar` + FontString `12 / 17` |
| Tooltip toggle | `UICheckButtonTemplate` или компактный кастомный switch |
| Диалог импорта | Modal Frame, `UIPanelScrollFrameTemplate` + многострочный EditBox, Preview и Import |

Современный вид достигается не CSS, а собственными небольшими `.tga`/`.blp`-текстурами, отступами, фиксированной типографикой и аккуратными состояниями hover/selected. Закругления и мягкие тени из макета придётся имитировать 9-slice-текстурами. В MVP допустимы прямые углы и тонкая золотая рамка, если структура и плотность сохранены.

### Что лучше не использовать в MVP

- AceGUI для всего окна: он ускоряет настройки, но усложняет точное повторение макета и увеличивает дистрибутив.
- новый Retail `ScrollBox`: shared UI-код быстро меняется, а обычный `ScrollFrame` переносимее между Classic-клиентами.
- Encounter Journal как база: в TBC Anniversary нельзя рассчитывать на полный современный журнал добычи.
- XML-разметку ради самой XML: чистый Lua быстрее для небольшого динамического интерфейса. XML можно добавить позже для повторяющихся templates.

### Логика правой панели

Для выбранных активных списков:

1. собрать недостающие entries;
2. сопоставить каждый `itemID` с одним или несколькими sources;
3. сгруппировать `instance → boss`;
4. отрисовать все боссы выбранного рейда;
5. `count = 0` — серый; `count > 0` — жёлтый;
6. после имени показать count и предметы;
7. неизвестные/небоссовые источники вынести в секции «Создание», «Репутация», «PvP», «Другое».

Количество должно считаться по entry, а не по уникальным itemID: два планируемых кольца — два требования.

## 13. Несколько версий WoW без переписывания

Blizzard прямо указывает, что версии Classic делят значительную часть UI-кода с современным WoW, но патчи всё равно ломают аддоны; API Classic 1.15.9 будет близок к TBC 2.5.6, но не идентичен: [официальное сообщение](https://us.forums.blizzard.com/en/wow/t/user-interface-updates-in-classic/2325408).

Рекомендуемая граница:

```lua
GameAdapter.GetItemInfo(itemID)
GameAdapter.RequestItem(itemID)
GameAdapter.GetTooltipItem(tooltip)
GameAdapter.GetOwnedItemLinks()
GameAdapter.GetCharacterKey()
```

| Версия | Главное различие | Стратегия |
|---|---|---|
| TBC Anniversary | Текущий MVP, Interface 20506 | Основная реализация и тесты |
| Classic Era | Отдельный TOC; текущая 1.15.8, скоро 1.15.9 | Тот же core, Vanilla data pack |
| Season of Discovery | Делит Classic-клиент, но другие предметы/фазы | Отдельный SoD data pack и явная проверка режима |
| WotLK | Нет смысла обещать поддержку неактуального клиента без тестовой среды | Добавить TOC/adapter, когда есть живой целевой клиент |
| Cataclysm | Аналогично: собственные reforging/сокеты/API-особенности | Отдельный adapter и fixtures |

[CurseForge Multi-TOC](https://support.curseforge.com/support/solutions/articles/9000209856-multi-toc-for-world-of-warcraft-addons) позволяет держать несколько TOC в одном проекте, но номера Interface всё равно нужно обновлять для каждого flavor.

Не стоит в первой версии писать `if game == ...` по всему коду. Отличаться должны только adapter и data pack.

## 14. Бесплатный стек

| Инструмент | Цена | Зачем |
|---|---:|---|
| VS Code или VSCodium | $0 | Редактирование Lua |
| Lua Language Server | $0 | Подсказки и поиск ошибок |
| Git + публичный GitHub | $0 | История, резервная копия, видимый исходный код |
| WoW TBC Anniversary 2.5.6 | Уже у игрока | Реальный тест API и UI |
| `/console scriptErrors 1` + BugSack/BugGrabber | $0 | Видеть Lua-ошибки |
| `luacheck` | $0 | Статическая проверка Lua |
| rxi/json.lua | $0, MIT | JSON decode |
| AtlasLoot GPL data + собственный генератор | $0, GPL-2.0 | Источники добычи |
| CurseForge/Wago/GitHub Releases | $0 | Распространение |

Blizzard требует, чтобы аддоны были бесплатными, код был видимым, а аддон не показывал рекламу и не вредил производительности: [UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534/1).

Обязательного Ace3, сервера, базы данных, платного API или CI для MVP нет.

## 15. План MVP на 3–5 дней

### День 1 — каркас, данные и импорт

**Результат:** `/sx` открывает окно импорта; валидный JSON создаёт список для текущего персонажа и переживает `/reload`.

- TOC 20506, загрузка, slash-команда.
- DB v1, профиль текущего GUID, миграции.
- rxi/json.lua.
- Sixty adapter, preview, ошибки и аварийный список itemID.
- Сохранение `itemID`, slot, phase, gems, enchant.
- Fixtures: минимальный, полный и повреждённый export.

**Готово, если:** повторный импорт обновляет выбранный список без потери остальных.

### День 2 — быстрый индекс и tooltip

**Результат:** предмет в сумке, чате и у продавца показывает `Sx Upgrades` и все списки.

- `itemID → memberships`.
- `OnTooltipSetItem` для четырёх стандартных tooltip.
- item cache и `ITEM_DATA_LOAD_RESULT`.
- Настройка отключения tooltip.
- Тест вместе с Pawn/AtlasLoot.

**Готово, если:** один предмет одновременно показывает Main BiS, Offspec и PvP без дубликатов строк.

### День 3 — главное окно по макету

**Результат:** рабочие три колонки с профилем, чипами списков, слотами и предметами.

- Theme/Widgets, movable frame, сохранение позиции.
- Пулы строк вместо создания новых frames при каждом обновлении.
- Список слотов, предметы, quality colors, стандартные hover tooltips.
- Import и Settings в верхней панели.
- Базовые enUS/ruRU.

**Готово, если:** UI работает после `/reload`, на масштабе 0.8–1.2 и не выдаёт Lua-ошибок.

### День 4 — рейды и боссы

**Результат:** правая панель группирует нужные предметы по рейду/боссу, красит bosses и показывает count.

- Нормализованный GPL source pack.
- `byItem` и `bossNeeds`.
- Токены и множественные источники хотя бы для актуальных phase 1–3 raids.
- Серые/жёлтые боссы, раскрытие, item buttons.
- «Источник не найден» и небоссовые секции.

**Готово, если:** для контрольного набора все известные вещи попадают к правильным боссам.

### День 5 — полировка и релиз-кандидат

**Результат:** устанавливаемый zip с README, лицензиями и ручным чек-листом.

- Скан экипировки/сумок и простой статус `owned`.
- Прогресс активного списка.
- Ошибки импорта человеческим языком.
- Производительность, утечки frames, конфликт tooltip.
- GPL attribution, MIT notice для JSON.
- Проверка чистой установки и обновления с предыдущей DB.

### Если есть только три дня

Отложить:

- автоматический owned/progress;
- точную проверку камней и чар;
- токенные/небоссовые источники за пределами актуальной фазы;
- ruRU-переводы всех боссов;
- масштабирование и сложные анимации.

Не откладывать импорт, профили, несколько списков, tooltip и базовую правую панель — это ядро продукта.

## 16. Критерии готовности MVP

- Чистая установка запускается в `_anniversary_/Interface/AddOns/SxUpgrades` без ошибок.
- Один актуальный экспорт Sixty импортируется не более чем за три действия внутри игры: открыть Import, вставить, подтвердить.
- Можно создать минимум три списка и включить их одновременно.
- Один itemID корректно перечисляет все включённые списки в tooltip.
- Данные разных персонажей не смешиваются.
- Все боссы выбранного рейда видны; нужные жёлтые, остальные серые.
- Предметы в окне имеют стандартный GameTooltip и Shift-click в чат.
- Незакэшированный предмет сначала показывает placeholder, затем обновляется.
- `/reload` не теряет данные, настройки и позицию окна.
- Отключение Sx tooltip полностью убирает его строки.
- При неизвестном источнике нет ложного босса.

## 17. Тестовый чек-лист

### Импорт

- [ ] Полный JSON с items, gems, enchant, wishlist.
- [ ] JSON без talents/buffs.
- [ ] JSON без gems/enchant.
- [ ] Пустой `items`.
- [ ] Повреждённый JSON.
- [ ] Числовой ID как строка.
- [ ] Неизвестный slot.
- [ ] Очень длинная вставка.
- [ ] Повторный импорт в существующий список.
- [ ] Импорт как новый список.
- [ ] Export другого класса/версии показывает предупреждение.
- [ ] Аварийный список `itemID` и item links.

### Профили и списки

- [ ] Main, Offspec, PvP хранятся одновременно.
- [ ] Один предмет входит во все три.
- [ ] Отключённый список исчезает из tooltip и boss counts.
- [ ] Персонаж B не меняет списки персонажа A.
- [ ] Два кольца/аксессуара считаются двумя entries.
- [ ] Удаление списка перестраивает индекс.

### Tooltip

- [ ] Сумка и экипировка.
- [ ] Ссылка в чате/ItemRefTooltip.
- [ ] Торговец и сравнение предметов.
- [ ] Loot window.
- [ ] Предмет с пустым игровым кэшем.
- [ ] Повторное наведение не удваивает строки.
- [ ] Pawn, AtlasLoot и BiS-Tooltip включены одновременно.
- [ ] Tooltip toggle выключен.

### UI и источники

- [ ] Окно перемещается и запоминает позицию.
- [ ] ESC закрывает окно.
- [ ] Длинные русские/немецкие названия не вылезают за границы.
- [ ] Серый босс с count 0.
- [ ] Жёлтый босс с корректным count.
- [ ] Предмет с двумя источниками.
- [ ] Tier reward через token.
- [ ] Crafted/quest/PvP item не приписан боссу.
- [ ] Hover/Shift-click на каждом item button.
- [ ] Прогресс пересчитывается после получения/удаления вещи.

### Сохранение и обновление

- [ ] `/reload`.
- [ ] Выход из игры и повторный вход.
- [ ] Миграция DB v1 → v2 на копии данных.
- [ ] Повреждённый профиль не удаляет остальные.
- [ ] Обновление source pack не меняет пользовательские lists.

### Производительность

- [ ] 10 профилей × 10 списков не создают задержку tooltip.
- [ ] Индекс строится только при изменении данных.
- [ ] Прокрутка переиспользует строки.
- [ ] Нет постоянного `OnUpdate`-цикла.
- [ ] Нет сетевого или чат-спама.

## 18. Развитие после MVP

### Версия 1.1

- точная проверка enchantID/gemID у экипированных вещей и вещей в сумках;
- базовый автоматический owned-state;
- прогресс-бар активного списка;
- ручная поправка «получено/не получено»;
- улучшенное управление профилями и просмотр альтов;
- полные enUS/ruRU названия и fallback;
- экспорт/резервная копия внутренней строки Sx.

### Версия 1.2

- token/source indirection для всех TBC phases;
- варианты подсчёта прогресса: получено, экипировано, полностью зачаровано;
- сравнение разных entries одного itemID;
- account-wide просмотр и копирование списков между персонажами;
- необязательный AtlasLoot adapter;
- дополнительные tooltip-контексты сторонних UI.

### Позже

- отдельные data packs Classic Era и SoD;
- WotLK/Cataclysm только после теста на реально поддерживаемом клиенте;
- миграция новых вариантов экспорта Sixty;
- локализации deDE/frFR/esES/koKR/zhCN/zhTW;
- передача списков другим игрокам через addon messages с chunking/versioning;
- автоматические релизы и генератор источников с диффом изменений.

Синхронизацию по addon channel не следует включать раньше, чем будет стабильная локальная модель: она добавляет ограничения размера сообщения, версии протокола, доверие к отправителю и риск спама.

## 19. Реестр рисков

| Риск | Вероятность | Влияние | Снижение |
|---|---:|---:|---|
| Sixty меняет JSON | Средняя | Высокое | Adapter version, fixtures, preview, аварийный itemID import |
| Публичного API нет | Высокая/факт | Низкое при выбранном пути | Не зависеть от API |
| WoW не умеет HTTP | Факт | Высокое для auto-import | Copy/paste UX, понятная инструкция |
| Экспорт не содержит bosses | Факт | Высокое | Versioned source pack |
| AtlasLoot data ошибочна/устарела | Средняя | Среднее | Версия/происхождение, контрольные тесты, отчёт об ошибке |
| Изменение loot/phase в Anniversary | Средняя | Высокое | Отделить data pack от core, выпускать data-only update |
| GPL нарушена | Низкая при дисциплине | Высокое | GPL-2.0 Sx, LICENSE, attribution, опубликованный generator |
| Условия Sixty не допускают интеграцию | Неясно | Высокое | Только user-provided export, не копировать DB, получить разрешение |
| Tooltip-конфликт | Средняя | Среднее | HookScript/AddLine, dedupe, выключатель, совместные тесты |
| Незакэшированные items | Высокая | Низкое | RequestLoadItemData + event + placeholder |
| Неверная проверка gems/enchant | Средняя | Среднее | Различать generic link и owned instance, хранить исходный порядок |
| Два одинаковых itemID | Низкая-средняя | Среднее | Entries + inventory counts, не boolean |
| Защищённые функции/combat taint | Низкая | Среднее | Информационный UI, никаких secure actions/автоэкипировки |
| Локализация ломает layout | Средняя | Низкое | FontString width, ellipsis, tooltip full text, locale fallback |
| Повреждение SavedVariables | Низкая | Высокое | Миграции по шагам, atomic replace, backup/export |
| Scope превышает пять дней | Высокая | Высокое | Жёстко оставить gems check и sync после MVP |

## 20. Итоговая рекомендация

Начинать стоит **с нового небольшого аддона по гибридной схеме**:

1. собственные importer, профили, несколько списков, runtime index, tooltip и UI;
2. официальный ручной JSON Sixty как единственный основной вход;
3. локальный GPL-совместимый индекс источников, генерируемый из AtlasLoot TBC;
4. никакого backend, GraphQL, scraping или обязательного AtlasLoot;
5. gems/enchant сохранять сразу, а точную проверку выпустить в 1.1.

Форк AtlasLoot не рекомендуется: его кодовая база и устаревший UI значительно больше нужного, а главная ценность Sx Upgrades — не просмотр всех loot tables, а **точное отражение личного плана Sixty в игре**. Форк BiSGearCheck невозможен без разрешения из-за All Rights Reserved. MIT-код ThatsMyBis Viewer полезен как референс импорта, но его модель loot-council не совпадает с персональными gear sets.

Первый технический spike должен занять несколько часов: взять один реальный export fixture, импортировать его в Lua, построить `itemID → list names` и показать две строки в `GameTooltip`. Если это работает на 2.5.6 — самые рискованные части основного пользовательского сценария уже подтверждены. Правую панель затем можно подключить через отдельный source pack, не меняя importer или tooltip.

## Основные источники

- [Sixty Upgrades TBC](https://sixtyupgrades.com/tbc/) — сайт и проверенный экспорт, доступ 17.07.2026.
- [Sixty Upgrades Terms](https://sixtyupgrades.com/tbc/terms) — условия использования, доступ 17.07.2026.
- [Blizzard: User Interface Updates in Classic](https://us.forums.blizzard.com/en/wow/t/user-interface-updates-in-classic/2325408) — 2.5.6 и shared UI/API, 10.07.2026, доступ 17.07.2026.
- [Blizzard: TBC Classic 2.5.6 PTR](https://us.forums.blizzard.com/en/wow/t/the-burning-crusade-classic-256-ptr/2320189) — предупреждение авторам аддонов, 25.06.2026, доступ 17.07.2026.
- [Warcraft Wiki: ItemLink](https://warcraft.wiki.gg/wiki/Item_link) — item/enchant/gem fields, доступ 17.07.2026.
- [Warcraft Wiki: C_Item.RequestLoadItemData](https://warcraft.wiki.gg/wiki/API_C_Item.RequestLoadItemData) — асинхронный item cache, доступ 17.07.2026.
- [Warcraft Wiki: GameTooltip:SetHyperlink](https://warcraft.wiki.gg/wiki/API_GameTooltip_SetHyperlink) — стандартная item tooltip, доступ 17.07.2026.
- [AtlasLoot TBC Anniversary](https://www.curseforge.com/wow/addons/atlasloot-tbc-2026-anniversary) — текущий релиз, данные и GPLv2, доступ 17.07.2026.
- [AtlasLootClassic source](https://github.com/Hoizame/AtlasLootClassic) и [LICENSE](https://github.com/Hoizame/AtlasLootClassic/blob/master/LICENSE) — структура данных и GPL-2.0, доступ 17.07.2026.
- [rxi/json.lua](https://github.com/rxi/json.lua) и [MIT license](https://github.com/rxi/json.lua/blob/master/LICENSE) — JSON decoder, доступ 17.07.2026.
- [CurseForge Multi-TOC](https://support.curseforge.com/support/solutions/articles/9000209856-multi-toc-for-world-of-warcraft-addons) — упаковка нескольких WoW flavors, доступ 17.07.2026.
- [Blizzard UI Add-On Development Policy](https://us.forums.blizzard.com/en/wow/t/ui-add-on-development-policy/24534/1) — бесплатность, видимый код и ограничения, доступ 17.07.2026.
