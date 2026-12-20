; ===== Cooldown data for Keybinds.ahk and ScreenWatch.ahk (both #Include this) =====
; So nobody has to type cooldowns: a move / spell typed on the Hotbar tab gets these automatically
; (you can still change any number in its box; what you type wins and is saved by move name).
; Sources: Rogue Lineage Assist Tool (github.com/rtcsim244144-hash/Rogue-Lineage-Assist-Tool, Nov 2026: base cooldowns,
; buff lengths, the spell list from the wiki) and SirBBB's Cooldown Indicator v1.2 (snap cooldowns).
; Buffs (Agility, Bane ...) = how long the buff lasts + its cooldown (the cooldown starts when the buff ends).

; Move / spell name -> "normal cooldown,snap cooldown" in seconds (empty = none)
CdDefaults() {
    static t := ""
    if IsObject(t)
        return t
    t := {}
    t["Abyssal Scream"] := "15.5,"
    t["Action Surge"] := "20,"
    t["Agility"] := "40,"
    t["Angel Ray"] := "20.6,"
    t["Armis"] := ","
    t["Awakened"] := "85.5,"
    t["Axe Kick"] := "9,"
    t["Azure Ignition"] := "0.5,"
    t["Bane"] := "35,"
    t["Blade Crash"] := "20,"
    t["Blade Flash"] := "10,"
    t["Bladeflip"] := "15,"
    t["Blade Flip"] := "15,"
    t["Bloodletter"] := "15,"
    t["Brandish"] := "11,"
    t["Calm Mind"] := "45,"
    t["Celeritas"] := ","
    t["Chain Pull"] := "15.6,"
    t["Contrarium"] := ","
    t["Counterthrow"] := "18.5,"
    t["Darkflame Burst"] := "5,"
    t["Decompose"] := "29.85,"
    t["Deep Sacrifice"] := "15.5,"
    t["Demon Flip"] := "8,"
    t["Demon Step"] := "0.5,"
    t["Dragon Roar"] := "15,"
    t["Elegant Slash"] := "10.5,"
    t["Enshroud"] := "60,"
    t["Ethereal Strike"] := "15.5,"
    t["Fallen Lightning"] := "5,"
    t["Fimbulvetr"] := ","
    t["Flame Charge"] := "5,"
    t["Flock"] := "27,"
    t["Floresco"] := ",5.85"
    t["Flowing Counter"] := "10,"
    t["Fulmineus"] := "3,"
    t["Gate"] := ",6.5"    ; snap: starts when you press Enter on the place you typed (Assist Tool)
    t["Gelidus"] := ",4.85"
    t["Grapple"] := "7.5,"
    t["Grudge"] := "16,"
    t["Harpoon"] := "10,"
    t["Hoppa"] := ",6.85"
    t["Hunter's Focus"] := "30,"
    t["Hyper Body"] := "120,"
    t["Hystericus"] := ","
    t["Ice Charge"] := "5,"
    t["Ignis"] := ",9.85"
    t["Impale"] := "15.5,"
    t["Impure Crystals"] := "5,"
    t["Inferi"] := ","
    t["Interrogation"] := "25.5,"
    t["Joyous Dance"] := "10,"
    t["Leg Breaker"] := "11,"
    t["Lethality"] := "30.5,"
    t["Leviathan Plunge"] := "75,"
    t["Light Piercer"] := "9,"
    t["Lightning Drop"] := "12,"
    t["Lightning Elbow"] := "10.5,"
    t["Manus Dei"] := ","
    t["Monastic Stance"] := "42,"
    t["Needle's Eye"] := "10.5,"
    t["Nocere"] := ","
    t["Ocean's Protection"] := "60,"
    t["Owl Slash"] := "10.8,"
    t["Pavise"] := "60,"
    t["Percutiens"] := "5,"
    t["Pommel Strike"] := "15.5,"
    t["Power Surge"] := "17.5,"
    t["Puncture"] := "19,"
    t["Rift Dive"] := "26,"
    t["Rising Dragon"] := "11.5,"
    t["Sagitta Sol"] := ","
    t["Sanguinity"] := "18.5,"
    t["Scathing Strike"] := "12.5,"
    t["Serpent Strike"] := "15.5,"
    t["Shadow Fan"] := "10.5,"
    t["Shadowrush"] := "8.7,"
    t["Shoulder Bash"] := "16,"
    t["Skewer"] := "12,"
    t["Smite"] := "15.5,"
    t["Snarvindur"] := ",7.85"
    t["Song Of Lethargy"] := "10,"
    t["Spear Crusher"] := "8.5,"
    t["Spin Kick"] := "10.5,"
    t["Subzero Strike"] := "15.5,"
    t["Swallow Reversal"] := "15,"
    t["Sweet Soothing"] := "10,"
    t["Symphony Of Horses"] := "10,"
    t["Telekinetic Weapon"] := "10.5,"
    t["Telorum"] := "3,5.15"
    t["Tempest Soul"] := "15,"
    t["Tenebris"] := ","
    t["The Waaith"] := "1,"
    t["Thunder Charge"] := "5,"
    t["Thunder Spear Crash"] := "15,"
    t["Tidal Trident"] := "14,"
    t["Trahere"] := ","
    t["Trickstus"] := ","
    t["Triple Dagger Throw"] := "10.5,"
    t["Triple Slash"] := "10,"
    t["Triple Strike"] := "16,"
    t["Velo"] := ","
    t["Verdien"] := ",6.85"
    t["Verto"] := ",21.5"                 ; right-click (Snap column); it also resets every non-spell cooldown
    t["Vinifera's Song"] := "10,"
    t["Viribus"] := "3,"
    t["White Fire Charge"] := "5,"
    t["Wing Soar"] := "17,"
    t["Withstand"] := "6,"
    t["Wrathful Leap"] := "11.6,"
    t["Zealous Lunge"] := "15.5,"
    return t
}

; Every spell (Rogue Lineage wiki, Nov 2026; seasonal / removed spells left out)
AllSpells() {
    return "Celeritas, Trickstus, Sagitta Sol, Hystericus, Tenebris, Viribus, Velo, Telorum, Armis, Gate, Snarvindur, Ignis, Gelidus, Nocere, Trahere, Manus Dei, Fimbulvetr, Contrarium, Percutiens, Hoppa, Inferi, Fulmineus, Verdien, Floresco"
}

; Spells that can be snapped (right-click)
SnappableSpells() {
    return "Celeritas, Trickstus, Sagitta Sol, Hystericus, Tenebris, Viribus, Velo, Telorum, Armis, Gate, Snarvindur, Ignis, Gelidus, Nocere, Manus Dei, Fimbulvetr, Contrarium, Percutiens, Hoppa, Verdien, Floresco"
}

; Verto only resets weapon moves. Moves that AREN'T tied to your weapon keep their cooldown:
; Grapple, Dragon Sage moves, Oni moves (spells are skipped separately - see AllSpells)
VertoKeeps() {
    return "Grapple"
        . ", Lightning Drop, Lightning Elbow, Monastic Stance"      ; Dragon Sage
        . ", Demon Flip, Axe Kick, Demon Step"                       ; Oni
}

; Snarvindur cast normally (left-click) puts every snap spell on this cooldown (seconds)
SnarvSnapCd() {
    return 4.5
}
