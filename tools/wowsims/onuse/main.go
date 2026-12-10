// tools/wowsims/onuse/main.go: the on-use item export (TRK-1). Run inside a wowsims/forever checkout at export.lua's pin
// (tools/wowsims/onuse/run.sh copies it to tools/hekilionuse/ there): every database item with an on-use effect or a
// registered item effect is worn by a level 60 character of each class in turn, and every major cooldown the sim
// registers on that item is listed with the type wowsims gave it at run time (InferCDType and the like decide it).
// Output, one tab-separated row per item, by item ID: item, slot, use spell, cooldown s, category, category cooldown s,
// buff duration s, kind (offensive: a DPS or Mana type; defensive: Survival without DPS or Mana), the type bits, the
// class that wore it, the name. Items no class registers a major cooldown for go to stderr with the reason.
package main

import (
	"fmt"
	"os"
	"slices"
	"sort"
	"strings"
	"time"

	"github.com/wowsims/forever/assets/database"
	"github.com/wowsims/forever/sim"
	"github.com/wowsims/forever/sim/core"
	"github.com/wowsims/forever/sim/core/proto"
	"github.com/wowsims/forever/sim/core/simsignals"
)

type wearer struct {
	class proto.Class
	spec  func() *proto.Player
}

var wearers = []wearer{
	{proto.Class_ClassWarrior, func() *proto.Player {
		return &proto.Player{Spec: &proto.Player_DpsWarrior{DpsWarrior: &proto.DpsWarrior{Options: &proto.DpsWarrior_Options{
			ClassOptions: &proto.WarriorOptions{DefaultStance: proto.WarriorStance_WarriorStanceBerserker}}}}}
	}},
	{proto.Class_ClassMage, func() *proto.Player {
		return &proto.Player{Spec: &proto.Player_Mage{Mage: &proto.Mage{Options: &proto.Mage_Options{ClassOptions: &proto.MageOptions{}}}}}
	}},
	{proto.Class_ClassRogue, func() *proto.Player {
		return &proto.Player{Spec: &proto.Player_Rogue{Rogue: &proto.Rogue{Options: &proto.Rogue_Options{ClassOptions: &proto.RogueOptions{}}}}}
	}},
	{proto.Class_ClassHunter, func() *proto.Player {
		return &proto.Player{Spec: &proto.Player_Hunter{Hunter: &proto.Hunter{Options: &proto.Hunter_Options{ClassOptions: &proto.HunterOptions{}}}}}
	}},
	{proto.Class_ClassPriest, func() *proto.Player {
		return &proto.Player{Spec: &proto.Player_DpsPriest{DpsPriest: &proto.DpsPriest{Options: &proto.DpsPriest_Options{ClassOptions: &proto.PriestOptions{}}}}}
	}},
	{proto.Class_ClassDruid, func() *proto.Player {
		return &proto.Player{Spec: &proto.Player_BalanceDruid{BalanceDruid: &proto.BalanceDruid{Options: &proto.BalanceDruid_Options{ClassOptions: &proto.DruidOptions{}}}}}
	}},
	{proto.Class_ClassShaman, func() *proto.Player {
		return &proto.Player{Spec: &proto.Player_ElementalShaman{ElementalShaman: &proto.ElementalShaman{Options: &proto.ElementalShaman_Options{ClassOptions: &proto.ShamanOptions{}}}}}
	}},
	{proto.Class_ClassPaladin, func() *proto.Player {
		return &proto.Player{Spec: &proto.Player_RetributionPaladin{RetributionPaladin: &proto.RetributionPaladin{Options: &proto.RetributionPaladin_Options{ClassOptions: &proto.PaladinOptions{}}}}}
	}},
	{proto.Class_ClassWarlock, func() *proto.Player {
		return &proto.Player{Spec: &proto.Player_Warlock{Warlock: &proto.Warlock{Options: &proto.Warlock_Options{ClassOptions: &proto.WarlockOptions{}}}}}
	}},
}

var slotNames = map[proto.ItemSlot]string{
	proto.ItemSlot_ItemSlotHead: "head", proto.ItemSlot_ItemSlotNeck: "neck", proto.ItemSlot_ItemSlotShoulder: "shoulder",
	proto.ItemSlot_ItemSlotBack: "back", proto.ItemSlot_ItemSlotChest: "chest", proto.ItemSlot_ItemSlotWrist: "wrist",
	proto.ItemSlot_ItemSlotHands: "hands", proto.ItemSlot_ItemSlotWaist: "waist", proto.ItemSlot_ItemSlotLegs: "legs",
	proto.ItemSlot_ItemSlotFeet: "feet", proto.ItemSlot_ItemSlotFinger1: "finger", proto.ItemSlot_ItemSlotFinger2: "finger",
	proto.ItemSlot_ItemSlotTrinket1: "trinket", proto.ItemSlot_ItemSlotTrinket2: "trinket",
	proto.ItemSlot_ItemSlotMainHand: "main_hand", proto.ItemSlot_ItemSlotOffHand: "off_hand", proto.ItemSlot_ItemSlotRanged: "ranged",
}

type mcd struct {
	typ          core.CooldownType
	spell        int32 // the cooldown's own spell, when it is registered under one (Jom Gabbar)
	cd, sharedCD time.Duration
}

// Each class's major cooldowns wearing nothing: an item's are the ones its wearer adds to these, whatever action
// ID wowsims registers them under (an item's, or a spell's).
var baseline = map[proto.Class]map[core.ActionID]bool{}

// The major cooldowns a character of class w wearing the item in its slot adds to its baseline (item nil: records
// the baseline).
func wear(w wearer, item *core.Item, slot proto.ItemSlot) (found []mcd, err error) {
	defer func() {
		if r := recover(); r != nil {
			err = fmt.Errorf("%v", r)
		}
	}()
	items := make([]*proto.ItemSpec, proto.ItemSlot_ItemSlotRanged+1)
	for i := range items {
		items[i] = &proto.ItemSpec{}
	}
	if item != nil {
		items[slot].Id = item.ID
	}
	player := w.spec()
	player.Name, player.Class, player.Race = "Wearer", w.class, raceFor(w.class)
	player.Equipment = &proto.EquipmentSpec{Items: items}
	player.Consumables = &proto.ConsumesSpec{}
	player.Buffs = &proto.IndividualBuffs{}
	player.Rotation = &proto.APLRotation{}
	player.Profession1, player.Profession2 = proto.Profession_Engineering, proto.Profession_Enchanting
	s := core.NewSim(&proto.RaidSimRequest{
		SimOptions: &proto.SimOptions{RandomSeed: 1},
		Raid:       &proto.Raid{Parties: []*proto.Party{{Players: []*proto.Player{player}, Buffs: &proto.PartyBuffs{}}}},
		Encounter:  &proto.Encounter{Targets: []*proto.Target{{Name: "target", Level: 63}}, Duration: 180},
	}, simsignals.CreateSignals())
	s.Reset()
	character := s.Raid.Parties[0].Players[0].GetCharacter()
	if item == nil {
		baseline[w.class] = map[core.ActionID]bool{}
		for _, m := range character.GetMajorCooldowns() {
			baseline[w.class][m.Spell.ActionID] = true
		}
		return nil, nil
	}
	for _, m := range character.GetMajorCooldowns() {
		if baseline[w.class][m.Spell.ActionID] {
			continue
		}
		f := mcd{typ: m.Type, spell: m.Spell.ActionID.SpellID}
		if m.Spell.CD.Timer != nil {
			f.cd = m.Spell.CD.Duration
		}
		if m.Spell.SharedCD.Timer != nil {
			f.sharedCD = m.Spell.SharedCD.Duration
		}
		found = append(found, f)
	}
	return found, nil
}

func raceFor(class proto.Class) proto.Race {
	switch class {
	case proto.Class_ClassPaladin:
		return proto.Race_RaceHuman
	case proto.Class_ClassDruid:
		return proto.Race_RaceTauren
	case proto.Class_ClassMage, proto.Class_ClassWarlock, proto.Class_ClassPriest:
		return proto.Race_RaceUndead
	}
	return proto.Race_RaceOrc
}

func kindOf(t core.CooldownType) string {
	switch {
	case t.Matches(core.CooldownTypeDPS | core.CooldownTypeMana):
		return "offensive"
	case t.Matches(core.CooldownTypeSurvival):
		return "defensive"
	}
	return ""
}

func typeBits(t core.CooldownType) string {
	var parts []string
	for _, b := range []struct {
		t core.CooldownType
		n string
	}{{core.CooldownTypeMana, "Mana"}, {core.CooldownTypeDPS, "DPS"}, {core.CooldownTypeExplosive, "Explosive"},
		{core.CooldownTypeSurvival, "Survival"}, {core.CooldownTypeHealing, "Healing"}} {
		if t.Matches(b.t) {
			parts = append(parts, b.n)
		}
	}
	if len(parts) == 0 {
		return "Unknown"
	}
	return strings.Join(parts, "+")
}

func secs(d time.Duration) string {
	if d <= 0 {
		return "-"
	}
	return strings.TrimSuffix(strings.TrimRight(fmt.Sprintf("%.3f", d.Seconds()), "0"), ".")
}

func main() {
	sim.RegisterAll()
	for _, w := range wearers {
		if _, err := wear(w, nil, 0); err != nil {
			panic(err)
		}
	}
	db := database.Load()
	var ids []int32
	seen := map[int32]bool{}
	for _, it := range db.Items {
		onUse := slices.ContainsFunc(it.ItemEffects, func(e *proto.ItemEffect) bool { return e.GetOnUse() != nil })
		if (onUse || core.HasItemEffect(it.Id)) && !seen[it.Id] {
			seen[it.Id] = true
			ids = append(ids, it.Id)
		}
	}
	sort.Slice(ids, func(i, j int) bool { return ids[i] < ids[j] })
	fmt.Println("# item\tslot\tuse spell\tcooldown\tcategory\tcategory cooldown\tbuff\tkind\ttype\tworn by\tname")
	for _, id := range ids {
		item := core.GetItemByID(id)
		if item == nil {
			continue
		}
		slots := core.EligibleSlotsForItem(item)
		if len(slots) == 0 {
			continue
		}
		var effect *proto.ItemEffect
		for _, e := range item.ItemEffects {
			if e.GetOnUse() != nil {
				effect = e
				break
			}
		}
		var got []mcd
		var by proto.Class
		var reasons []string
		for _, w := range wearers {
			if !item.UsableBy(w.class) {
				continue
			}
			found, err := wear(w, item, slots[0])
			if err != nil {
				reasons = append(reasons, fmt.Sprintf("%s: %v", w.class, err))
				continue
			}
			if len(found) > 0 && got == nil {
				got, by = found, w.class
			} else if len(found) > 0 && found[0] != got[0] {
				fmt.Fprintf(os.Stderr, "%d\t%s\t%s reads %s, %s %s\n", id, item.Name, w.class, typeBits(found[0].typ), by, typeBits(got[0].typ))
			}
		}
		if len(got) == 0 {
			if effect != nil {
				fmt.Fprintf(os.Stderr, "%d\t%s\tno major cooldown (item effect registered: %v)\t%s\n", id, item.Name,
					core.HasItemEffect(id), strings.Join(reasons, "; "))
			}
			continue
		}
		m := got[0]
		if len(got) > 1 {
			fmt.Fprintf(os.Stderr, "%d\t%s\t%d major cooldowns, the first kept\n", id, item.Name, len(got))
		}
		kind := kindOf(m.typ)
		if kind == "" {
			fmt.Fprintf(os.Stderr, "%d\t%s\tuntyped (%s)\n", id, item.Name, typeBits(m.typ))
			continue
		}
		spell, category, catCD, buff := fmt.Sprint(m.spell), "-", secs(m.sharedCD), "-"
		if effect != nil {
			spell = fmt.Sprint(effect.BuffId) // the use spell the client reports, whatever the cooldown is registered under
		} else if m.spell == 0 {
			fmt.Fprintf(os.Stderr, "%d\t%s\tno use spell\n", id, item.Name)
			continue
		}
		if effect != nil {
			if c := effect.GetOnUse().CategoryId; c > 0 {
				category = fmt.Sprint(c)
			}
			buff = secs(time.Duration(effect.EffectDurationMs) * time.Millisecond)
		}
		if category == "-" {
			catCD = "-"
		}
		fmt.Printf("%d\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\t%s\n", id, slotNames[slots[0]], spell, secs(m.cd), category, catCD,
			buff, kind, typeBits(m.typ), strings.TrimPrefix(by.String(), "Class"), item.Name)
	}
}
