# Free Bags — changelog

Newest first. Each release's notes come from `CHANGELOG.md` at the time it was published.

## Free Bags 0.8.1

- **New icon**: the whole Free suite has new icons, one object per addon in the same colours, easier to tell apart in the AddOns list and in Free Hub.

## Free Bags 0.8.0

- **Take Reagents**: a button at the bottom of the bank window brings the reagents of your bank back to your bags, as many as fit; the chat says how many are left when your bags are full. Type a search and it reads "Take <search>" and takes what the search finds, like Deposit. A bank bag you have hidden is left alone.
- **Categories in the bank**: the bank window has the same Categories button as the bags, with its own setting.
- With Categories and "Hide empty slots" both on, the number of free slots was wrong (it counted one). Fixed.

## Free Bags 0.7.1

- **Characters window (Alts)**: the bags, the bank and the keyring each have their own section, with the date they were last read.
- **Always up to date**: a character's bags are saved a few seconds after each change and when you log out, not only when the bags window closes. The bank is saved while it is open.
- **Full names**: each character is listed under its first name and surname, and two characters with the same first name are no longer mixed. Existing records move to the full name. When two of your characters could own a record, it stays as it is, marked "older data".
- A bank bag you have hidden is still saved.

## Free Bags 0.7.0

- **Free UI layout**: a new "Free UI" profile starts with the categories and the keyring shown. Both can be switched off as before.
- **Drop-down lists in Free Hub**: clicking a line of an open list works again.

## Free Bags 0.6.4

- **Bank bag slots**: a bag you picked up with a click can now be dropped in a bought slot with a click, not only by dragging it with the button held. Clicking a slot that already holds a bag swaps the two.
- The base bank slot has its own tooltip, and a click on an empty bank slot no longer dims it.

## Free Bags 0.6.3

- **Narrower options**: rows, tabs and the side list are tighter, so the options fit in a much smaller Free Hub window.
- **Open the bags** in the options shows the bags in front of Free Hub.

## Free Bags 0.6.2

- **New items stay put**: in the Categories view, the items you just got stay in the New group as long as your bags are open. Hovering one only turns its glow off, so you can read its tooltip. When you close the bags, they go to their own category.

## Free Bags 0.6.1

- **Categories view**: the groups showed their titles but not their items. The items are back, and so are the empty slots.

## Free Bags 0.6.0

- **Item level search**: type `ilvl>=600`, `ilvl<500`, `ilvl=580` or `ilvl:580-600` in the search box, alone or with a name or type; other items fade as usual.
- **Deposit**: with the bank open, the Deposit button reads "Deposit Reagents" and moves the reagents from your bags into the bank all at once, with the game's own deposit. Type a search and it reads "Deposit <search>" and moves what the search finds. Nothing moves on its own.
- **Bank bag slots**: the bank window shows its bag slots (the base bank and the bank bags), greyed out until you buy them. Click a bag to show or hide its items. **Buy bag slot** shows the next slot's price and asks the game's own purchase button to buy it.
- **Keyring slot**: with the keyring shown in the bags, it always has an empty slot to drop a key into; the next one appears when one fills, up to the keyring's capacity. Nothing changes in the bank.
- **Bank slots**: slot 1 is the base bank, always there; the next slot to buy is offered (a free first purchase is shown as free); each slot shows its state at a glance: bought and empty, bought with a bag, next to buy (orange, price on hover), or locked. Drag a bag out of its slot or drop one in, as in the game's bank.
- **Bank layout**: the bank bag slots sit under the header, like the bags' bag slots. Hiding a bag no longer moves the window or leaves its slots on top of the bag bar.
- **Bank keyring**: the keys no longer appear in the bank window; the keyring and the reagent bag are never listed as bank containers.
- **Alts**: a grid of the items of your other characters, as in the bags window (read only): pick a character from the list, filter by name or type, hover for the item's tooltip. It shows each character's bags and bank as they were at its last close. Characters need one close of their bags and bank after this update to appear. Can be turned off in Options.
- **Diagnosis**: `/fbags banks` prints the bank containers and the keyring's ID as the client gives them.
- **Sort diagnosis**: `/fbags sortdiag` prints the state of the Sort buttons, the locked slots of the bags and the bank, the client's bank lock reason, what the last Sort click saw, and whether the slots' order changed 2 s after it.
- **Fixes**: the bank's Sort button sorts the character bank with the game's current sort call (`SortBank`), as Baganator does on Forever; the Sort button is greyed out during a fight; item levels show on the first layout, without waiting for the item cache; the game's new-item glow stays hidden; a failing bag tooltip falls back to the plain line instead of an error.

## Free Bags 0.5.0

- **New item tally**: worn equipment counts in the new-item tally.

## Free Bags 0.4.0

- **Profiles under your full name**: names have a space on this server and the game gave the first name only, so two characters with the same first name (Decard Exe, Decard Cainn) shared their profile. Each character is now known by its full name and takes over the profile it had (its own copy when it was its old personal profile).
- **Windows in combat**: the options window closes when a fight starts and opens again when it ends (open in a fight, it could not be closed and Escape only emptied it).
- Shared library LibFreeLayout 3 (one switch for every Free addon's move mode).
- **Categories** (new button in the header, or Options › Groups): your items in labelled groups, as in Baganator: New, Quest items, Equipment, Consumables, Trade goods and reagents, Ammunition and bags, Other, Junk, then the empty slots. Better quality first in each group. The reagent bag and the keyring keep their own groups.

## Free Bags 0.3.1

- **Bag slots** in a band under the title: backpack, bags and reagent bag with their free slots; hover one and its slots stand out; drag a bag in or out to equip it.
- **Reagent bag apart**: its slots get a group of their own, with a labelled line.
- **Keyring** shown under the bags (its key binding then opens Free Bags), or hidden (the game's keyring window as before).
- Three icon buttons at the top of the bags switch these on and off (bag, flask, key); the same switches are in Slots › Groups.
- Fix: clicking "Bags" on Free Data Bars (or the bag key) could open and close the window in the same click, so nothing showed.
- Fix: the item level showed on every item (hearthstone, food, reagents...); it now shows on weapons and armour only.
- The Sort button is now an icon, with a tooltip.
- **New**: a "Sell grey items" button (coin icon) beside it: at a vendor, sells every grey item in a few passes and says what they earned. Can be hidden (Window › Header).

## Free Bags 0.3.0

- **Options window**: a side list (window, slots, items, bank, vendor, profiles), one column, every control aligned.
- Profiles: a character whose realm the game never gives (seen on this server) keeps its own profile; the Free UI layout could land on a profile shared by such characters.
- Free UI can place the bags and the bank in one go.
- New-item glow: Free Bags now tracks it itself (more of an item than at login, until you hover it): after a /reload items no longer all look new, and sorting does not light them up.
- The game's own new-item and shop glows are kept off the slots.
- The bank opens beside the bags (on the side with more room) until you move it.
- **Bank** in a Free Bags window (search, sort, item levels, quality borders) next to your bags; closing it closes the bank. Can be turned off.
- **Sell grey items** at vendors (off by default), with the total in the chat.
- **Live preview**: your bag window opens beside the options and shows every change at once; an "Open the bags" button in the options.
- **Window**: the corner it grows from, lock, background opacity, padding, title, Sort button, free slots and money can each be hidden.
- **Slots**: each bag on new rows, last bag first, hide empty slots (one kept to drop items on), empty slot shade, font and size of stack counts.
- **Items**: quality borders from white, green, blue or purple; item level place, size and quality colour; grey items and search opacity.
- The options are split into tabs (Window, Slots, Bank & vendor, Profiles).

## Free Bags 0.2.0

- **New items glow** until you hover them, so the loot you just picked up is easy to find (can be turned off).

## Free Bags 0.1.0

First version.

- All your bags in one compact window, opened by the bag key (the game's own windows stay closed; Forever's keyring keeps its own window).
- **Search** by name or type ("cloth", "potion"): other items fade out.
- Quality borders (green and better), item level on equipment, grey items dimmed.
- Free slots and your money at the bottom; **Sort** button (not during a fight).
- Columns, slot size, spacing and scale are yours to set; drag the window by its title.
- Options in Free Hub (or `/fbags options`), per-character profiles. Minimap button: left-click bags, right-click options.

## Free Bags 0.3.1

- **Bag slots** in a band under the title: backpack, bags and reagent bag with their free slots; hover one and its slots stand out; drag a bag in or out to equip it.
- **Reagent bag apart**: its slots get a group of their own, with a labelled line.
- **Keyring** shown under the bags (its key binding then opens Free Bags), or hidden (the game's keyring window as before).
- Three icon buttons at the top of the bags switch these on and off (bag, flask, key); the same switches are in Slots › Groups.
- Fix: clicking "Bags" on Free Data Bars (or the bag key) could open and close the window in the same click, so nothing showed.
- Fix: the item level showed on every item (hearthstone, food, reagents...); it now shows on weapons and armour only.
- The Sort button is now an icon, with a tooltip.
- **New**: a "Sell grey items" button (coin icon) beside it: at a vendor, sells every grey item in a few passes and says what they earned. Can be hidden (Window › Header).

## Free Bags 0.3.0

- **Options window**: a side list (window, slots, items, bank, vendor, profiles), one column, every control aligned.
- Profiles: a character whose realm the game never gives (seen on this server) keeps its own profile; the Free UI layout could land on a profile shared by such characters.
- Free UI can place the bags and the bank in one go.
- New-item glow: Free Bags now tracks it itself (more of an item than at login, until you hover it): after a /reload items no longer all look new, and sorting does not light them up.
- The game's own new-item and shop glows are kept off the slots.
- The bank opens beside the bags (on the side with more room) until you move it.
- **Bank** in a Free Bags window (search, sort, item levels, quality borders) next to your bags; closing it closes the bank. Can be turned off.
- **Sell grey items** at vendors (off by default), with the total in the chat.
- **Live preview**: your bag window opens beside the options and shows every change at once; an "Open the bags" button in the options.
- **Window**: the corner it grows from, lock, background opacity, padding, title, Sort button, free slots and money can each be hidden.
- **Slots**: each bag on new rows, last bag first, hide empty slots (one kept to drop items on), empty slot shade, font and size of stack counts.
- **Items**: quality borders from white, green, blue or purple; item level place, size and quality colour; grey items and search opacity.
- The options are split into tabs (Window, Slots, Bank & vendor, Profiles).
