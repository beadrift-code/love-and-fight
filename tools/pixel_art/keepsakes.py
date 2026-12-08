"""One-cell pixel miniatures. Each pattern is a silhouette drawn from its item's description."""
from PIL import Image, ImageColor, ImageFilter
from .canvas import INK, PARCH

# Deep shadow, local colour, lit plane, secondary material, brightest accent.
PALETTES={
    "brass":("#66503b","#af8052","#e8be7f","#807a79","#f6dda3"),
    "steel":("#414858","#758695","#bac8cb","#a88862","#edce94"),
    "herb":("#3c5148","#6b9780","#acc8a0","#96724e","#ede4b5"),
    "frost":("#414b69","#6988a3","#adcfdb","#877698","#e2eedc"),
    "plum":("#45384e","#796184","#b99ac3","#a58a66","#eadcaa"),
    "wine":("#593442","#a45263","#df8b87","#a17c52","#efd198"),
    "leather":("#594240","#966b4b","#cda574","#788784","#e3c28b"),
    "bone":("#685551","#b19b83","#e6d7ac","#88798a","#c27373"),
    "jade":("#35514d","#588e88","#a3d4bb","#b99b6a","#f2d791"),
    "coal":("#3d364a","#66586f","#9c95a7","#8d666c","#e59a79"),
}

# A period is background, an o cuts a true hole. Adjacent clusters share an ink outline.
CHARMS={
    "hermes_boots":("leather",".......ll/...gmgall/...gglll./...ssmmll/...smmll./...smm../...gagm./...smms./...mmml../..mmmmsml./.llmmmmmmll/ssssssmmmms"),
    "cloud_bottle":("frost","....ggg/....sss/....mlm/....m.m/...lm..m/..lm...sm/.lmm...ssm/.l..ll.lsm/.l.llwllll/.mllwwlllm/..mllllmm/...mmmmm"),
    "blizzard_bottle":("frost","....ggg/....msm/...lllll/....m.m/..ll...ll/.lm.a.a.sl/.l.mla..sl/.m.aaall.s/.m.aala..s/..m.a.a.m/...mmmmm"),
    "lucky_horseshoe":("steel","..ll.....ll/.lml.....mlm/lmam.....mam/lmm.......mm/lma.......am/lmm.......mm/.lml.....mmm/.lmaml..mamm/..lmmllllmm/...lammamm/.....mmmm"),
    "frog_leg":("herb",".......gag/.......gog/.....lmmg/..lllllmm/..lssmmms/...lmsmm/....llmm/...lmm../..mmm../.lm..lm/lm..mmml/l...m..ml"),
    "shadow_cape":("plum","....lmm/....lsmm/...ls.smm/....lggm/...lmsmmm/..lmssmmmm/..lmms.mmm/.lmms..mmm/.lms..ssmmm/lmm..ssmmmml/l...sm..mmml"),
    "grapple_spool":("steel",".........ll/........lms/.ll..lg.lmm/lggmlg..smm/lmggg....mm/lgglgg...ms/lmgggm..mms/.lmmmg..sm/..sssmlmm/...lgssm/...lmm"),
    "feather_pendant":("frost","g.........g/.g.......g/..gg...gg/...gaga/.....lmmml/....llmmm/...llmmlm/..llmmlm/..lmmlm/.llmll/.lmll/lm"),
    "sprint_anklet":("brass","........lll/......lllml/......llmm/..llllmmml/.lgggallm/lg....gml/lm....mm/lmg..mms/.lmmmm/..lms"),
    "wall_claws":("steel","..gggg/..gssg/..gmmgml/..lgmmml../...ggmll.l/...msmlm.l/...m..lm.l/..lm..lm.m/..l...l..m/.ll..ll.lm/.l...l..l"),
    "cobalt_shield":("frost","....lllll/..llmmmmml/.lmlgggmmml/lmlgmmmgmmml/lmgmlalmgmmm/lmgmlamlgmmm/lmgmllmlgmmm/lmlgmmmgmmml/.lmlgggmmsl/..lmmmmsml/...lmmmmml/.....lll"),
    "bezoar":("herb",".......mm/....mmllmm/...mlllaamm/..mllmmmslm/.mlmllmmmms/.mmmllssmms/lmlmmssmms/lmmmssmmm/.mmllmms/..mmms"),
    "adhesive_bandage":("bone","....mmm/..llllml/.lgmssllm/lglmmmlml/lgmlllmsl/lmllmsmms/.mmlmmmsm/..mmmsmmm/...mm..lml/........lmm/.........lll"),
    "brace_splint":("steel","..ll..ml/..lm..ml/..lm..ml/..ggaggg/..ms..ms/..lm..ml/..lm..ml/..ggaggg/..lm..ml/..mm..mm/..lmmmm"),
    "obsidian_skull":("coal","....llmmm/..llmlmmms/.lmmlmmmms/lmmlmmmmsss/lmmmmmmmmms/lms..mm..ms/.ms..ms..sm/..msmmssmm/...mmmmsms/...m.s.ms"),
    "thorns_ring":("herb","...l....a/..sm...lm/..mllmmlm/.lmm..mmm/lm......mm/lm.....mlm/lms.....mm/.mm....mmll/..mmlmmmm/....mm..m/........ml"),
    "band_regen":("wine","......la/..gg.llalm/...gglalmm/.llllllllmm/lmmg..gmmm/lmm....smm/lmm....smm/.lmm..mmm/..lmmmms/...lmmm"),
    "life_crystal_charm":("wine","g.........g/.gg.....gg/...g..gg/..lmggllm/.llmmllamm/lllmmlammmm/lmmsmmmmmsm/.mmsmmmmsm/..mmsmmms/...mmmlm/....mms/.....m"),
    "iron_skin_brooch":("steel","..g.....g/..mlggglm/..lllllmm/.lmllmlmm/.lmgllgmm/.lmmggmmm/..lmgamm/..lmggms/...lmms/....sm"),
    "phoenix_totem":("brass","l.........l/lm.......ml/.lml...lml/.lammlaaml/..lammamm/...lallm/....salal/..lllamm/...gaagg/....gmgg/...gmgmg/..llgggll"),
    "vampire_fang":("bone","..gggggga/..gmsggml/...lllllm/...lmmllm/...lmmllm/....mmllm/.....mll/.....mll/.....ml/....ml/....a"),
    "med_pouch":("leather","....gggg/....go.g/..lmmmmmmm/.lmgmmmmgml/.mlmmlmmsml/.mmlllllsms/.msmmlmmsms/.msmmssmsms/..mmmmmmms"),
    "feral_claws":("leather","..l..l..l/.lm.lm.lm/.mm.mm.mm/.lgmlgmlg./..lmmmmms/...lmmsms.l/...lammmlm/...lmmmmms/....gggmg/....sssss"),
    "titan_glove":("steel","..ll.ml.ml/.lmlmmlmml/.lmmmmmmlm/.lmmssmmmml/..lmlmlmlmm/..lmggggmmm/...lmammmm/....gllgg/....msmms/....lllll"),
    "sniper_scope":("steel","........mll/.......mlllm/.....gmllmml/....mggmlmm/...lmmgglm/..lmlmmmm./.lmllmms/.mlmmmms/lglmmml/lmmml/..ml"),
    "magic_quiver":("plum",".....l..l..l/.....ml.ll.ml/......m..m..m/......g.g..g/....llgaggg/....gllllg/...mmmlmm/...mmlmm/...gmgmm/..mmmmm/..mmlm/..gmg"),
    "gunpowder_horn":("bone",".........gg/.......gglg/......llmmg/.....llmmmg/..g..lmmmms/.ggmllmmmms/.g..lmmmms/.g..lmmms/.gm..mms/.lmmmmm/..lmmm"),
    "shark_tooth":("bone","g.........g/.g.......g/..g.....g/...g.ag.g/....gggg/..mmmlllmm/..mlmllmml/...mmllmm/....mmll/.....mml/......ml/.......l"),
    "destroyer_emblem":("wine","...l..l..l/..lm..l..ml/..lmgmlmgml/..smmgaamms/...lmagaml/..gllmmllg/.gg.lmml.gg/....lmmml/....mgagm/.....mmm"),
    "quick_loader":("brass","....lll/.lllmllm/lmlmllmm/lmlmmmmml/lmlmmmmlm/lgggggggm/lmmsmmsms/lmlmmlmms/.lgllgllg"),
    "pierce_sigil":("frost",".....ml/....lml/...llmml/..lmlaal/.lmmlalmm/lmslaalmm/.mslalmms/..mllmms/..lalmms/.la.ms/.l"),
    "ricochet_prism":("frost",".....l/.....ll/....lalm/....lall/...lwamlm/..llwwmlmm/..lwlmmllmm/.lwlmmllmmm/lwwllmlmmms/llllmllmmss/..lllmmss"),
    "executioner_seal":("wine","....gggg/..glllmmg/..gmlalmmg/..gmmalmsg/..gllmlmg/..lggggm/.lm....mm/.lm....mm/..lm..mm/...lmmm"),
    "berserk_heart":("wine","....ml..g/.ll.lm.gg/llmlmlmmlmm/lalllmmmsm/lmmmmlmmms/.llmmlmmms/.mllmllms/..mllmms/...mmms/....ms"),
    "armor_shredder":("steel",".....ggg/.....gog/..l..gmg..l/..ml.lmm.lm/..lmsmlmmml/.llmlgagml../..lmmgagmml/.lmlmmgmslm/....lmmml/...ml.lm/.......m"),
    "silent_muzzle":("plum","........gg/.......gog/.......mg/...lllmmlm/..lsslmlms/.lmlmsmms/.mlmlmms/lmmslms/lsmmlm/.lmm"),
    "miner_band":("brass",".......lll/....llllsm/...slggmm/...smglgg/..lllgglmg/.lm....msm/lm......mm/lm......mm/.lm....mm/..lmllmm/...mmmm"),
    "night_owl_lens":("plum","..l......l/..lm....ml/..gllglllg/.glslllsllg/lm.a.m.a.m/lm.a.m.a.m/.lmllgllml/..mmgggmm/....gmg/.....g"),
    "treasure_sonar":("brass",".....ggg/.....gog/....lgagl/..llmmmmlm/.lmllllmms/lmlmmsmlmm/lmlmlalmsm/lmlmmmmlmm/.lmlmmlmms/..lmmmmsl/...lgggl"),
    "lucky_charm":("jade","gg.......gg/.g.......g/..gg...gg/....ggag/...llggll/..lmlmmlml/.lmmggmmlm/.lmlaamlms/..mlggmms/...lmmms/.....gs/.....a"),
    "master_lockpick":("brass",".........lm/.........lm/......l..lm/......llml/..llll.ml/.lm..lmml/lm....mm/lm....mm/.lm..mm/..lmmm"),
    "extract_beacon":("frost",".....a/....lam/...mamalm/...mlalm/...lmaml/....lml/...gsmsg/...gmmmg/..lgggagl/..smmmsms/.llllllll"),
    "pack_mule":("leather","..llmmmmmml/llggggggggm/lmmsmllmmsm/lmssmggmmsm/lmmmsagmmml/.lmmggggmm/..lmsgmsmm/..lmmmmmm/..ggg.ggg"),
    "bomb_satchel":("coal","......aa/.....g...a/....llg/..llmsllm/.lmggmsmmm/lmmlmgsmmm/lmsmlmsmmm/lmsmglllmm/.lmmmmggm/..mmmmms"),
    "ore_magnet":("wine","..lll....lll/..lam....lam/..lmms..lmms/..lggm..lggm/..lmm....mmm/..lmm....mmm/..lmmm..mmms/...lmmmmmmm/....lmmmmms/.....lmmms"),
    "stamina_flask":("herb",".....gggg/.....mggm/.....llll/....lm.sm/....l..sm/..lll..sm/.lm.a..sml/lm.aa..sml/lm.aaallsml/lm..aaaamml/.lm..aamml/..llllmml"),
    "discount_card":("jade","........llll/.....lllmmlm/..llllmgammm/llmlgmmagmmm/lmlggmmlmmmm/lmmmlmlmggm/lggmlmgmm/.mmlmmm/..ll"),
    "greedy_coin":("brass","....lllll/..llmmmmlm/.lmmllllmlm/lmlmlmmlmlm/lmllammllmm/lmllgmlmlmm/lmlmlllmlmm/.lmmllllmm/..lmmmmmm/...llmml"),
    "insurance_seal":("wine",".....gllm/....glaml/....mggg/.....gm/....gggm/..ggglggg/.llmmmmmlm/..sssmssm/...lmlmml/..lm..mml/..l....ml"),
    "repair_kit":("steel",".....gggg/.....g..g/...llgllglmm/..lmlmmmmmlmm/.lllllllllll/lmmmgmggmmsm/lmmmaagmmmsm/lmmmmggmmmsm/lmmlmmmmlmmm/.llmmmmmllm"),
    "rose_brooch":("wine",".....mml/..llmlmml/..lmmsllml/.llslllmsml/.lmmlslmsl/.lmllmmllm/..mmlmlmm/....gmmg...g/..gg.gm..ggl/..lgggmgllg/......gmg/.......g"),
    "abyss_compass":("plum",".....g/..ll.g..ll/.lmmsgglmml/.l.mlllmm.l/gmllllmmlmmg/.lmlalmllml/.lmmmgmlmml/.lmllllmlml/..ll.g.mmml/....ggg..ml/.....g"),
}

SUPPLIES={
    "pot_heal":("wine",".....gggg/.....mggm/.....llll/....lm..ml/..ll.....mll/.llmllmllmmsl/llallllllmmmsl/lmamlwwlmmmmsm/lmmlwwwlmmmmsm/.lmmllwlmmsms/..lmllllmmms/...mmmmmmmm"),
    "med_antidote":("herb","....gagg/....mmgg/....llll/....l..m/...ll..mll/.lll.lllmlg/.lm..mmlm.g/.lm.aaamm.g/.lm..a.mmgg/.lmllalmms/.lmmmmmmms/.lllllllll"),
    "pot_feather":("frost","...........ll/.....ggg..llm/.....mlm.llml/.....l.m.llm/.....l.mllm/....lm.lmm/....l..ml/...ll..mml/...lm..sml/...lmllmml/....llmmml/.....lmmm"),
    "pot_crimson_elixir":("wine","....a...a/....aggga/.....mgg/.....lll/.....l.m/..ll.l.m.ll/..mlml.mlms/...mlalmms/...llmalms/....lmamms/.....lmms/......mm"),
    "gift_blood_wine":("wine","....ggg/....mgg/....aaa/....m.a/....m.m/....l.m/....l.m/...ll.ml/...lm.sm/...lmmms/...laags/...lgags/...lmmms/...lmmms"),
    "ore_copper":("leather",".....lll/....lamlm/..lllmmmlm/..lalmmsml/..mmmslllms/.llmsllalmsm/lalmlsmmmsms/lmmsmmmsmmms/.mmms..mmms"),
    "ore_iron":("steel","......llll/...lllmmml/..llmmsml/.mmmmssl..lm/....llmmmllm/..lllmmmsms/llmmmssmms/..mmssmlll/....llmmms/..llllmms"),
    "ore_gold":("brass","......llll/....llaaalm/..lllaaaaml/lllaalllmml/lalllmmlmmm/lmmmmlggmms/.lmmmlgmms/..lmmmms"),
    "ore_mithril":("frost",".......ll/......lalm/......lalm/..ll..lamm..l/..lml.lamm.ll/..lml.lamm.lm/..lmmllamlllm/...lmmmlmlmm/...lmmlmmlmm/....lmmmmlm/....lmmmsm"),
    "ore_bloodstone":("coal",".....llll/..lllmlmmm/.lmlssmsmms/lmlsaasmmms/lmsassassmms/lmsasssaalms/lmsaassamlms/.msmssaasms/..mmlsmmlm/....mmms"),
    "med_bandage":("bone","....lllll/..llmlmlll/.lmlmmllmlm/llmmlslmlml/lmlmlmllmms/lmmlmmlmmms/.lmmmlmmmsl/..mmmmmmsml/.....mm..llm/..........lll"),
    "med_splint":("leather","..ll....ll/..lm....lm/..lm...lm/..lllllll/..llmmmlm/...mm..lm/...lm..lm/...llllllll/....llmmlm/....lm..lm/....lm...m"),
    "relic_abyss_core":("plum","..l.....l/.lm...l.ml/.lm..lal.ml/lms.lawlm.ml/lm.lmwwalm.ml/lm..lawlm.ml/.m...lal..ml/.mm...l..ml/..lml...lm/...lllmlm"),
    "gift_silk_amber":("brass",".....l/....llml/...lllmmm/..lamllmlm/.lamgmlmmlm/lmmlgammmsm/lmmmggmmsms/.lmmmgmmsm/..lmllmms/...mmmmm"),
    "ammo_lead":("steel",".....lll/....lmmmlm/..lllmmssm/.lmmlmssmmm/llmsmmlllms/lmmmmlmmssm/.msmmmmmmsm"),
    "ammo_silver_ap":("steel","......l/.....lw..l/..l..lm.lw/.lw..lm.lm/.lm..mm.lm/.lm..gm.gm/.gmgaggagg/.mgmggmggm/.ggggggggg"),
    "ammo_abyss_tungsten":("plum","....ll...ll/...lalm.lalm/...lmmm.lmmm/..lmlmlmlmlm/..lmaamlmaam/..llmmlmlmml/..lggmmlggmm/..lmmmmmmmms"),
}


def miniature(spec):
    palette,drawing=spec
    colors=dict(zip("smlga",PALETTES[palette]))
    colors.update(k=INK,w=PARCH)
    rows=drawing.split("/")
    width=max(map(len,rows)); height=len(rows)
    if width>14 or height>14:
        raise ValueError(f"Miniature exceeds one-cell master: {drawing}")
    x0=(16-width)//2; y0=(16-height)//2
    ink=Image.new("RGBA",(16,16))
    holes=[]
    for dy,row in enumerate(rows):
        for dx,mark in enumerate(row):
            pos=(x0+dx,y0+dy)
            if mark=="o": holes.append(pos)
            elif mark!=".": ink.putpixel(pos,ImageColor.getcolor(colors[mark],"RGBA"))
    silhouette=Image.new("RGBA",ink.size,INK)
    silhouette.putalpha(ink.getchannel("A").filter(ImageFilter.MaxFilter(3)))
    silhouette.alpha_composite(ink)
    for pos in holes: silhouette.putpixel(pos,(0,0,0,0))
    return silhouette
