# What the environment kit is modelled on

Looked at on 2026-12-24. No picture was copied; these are notes on shape, layering and colour. The models: `build_nature.py`.

| Thing | What the references show | In the kit |
|---|---|---|
| Kelp forest | Layers: canopy, middle, forest floor. Low algae can carpet the reef until no rock shows; sponges and anemones share it ([NPS](https://www.nps.gov/chis/learn/nature/kelp-forests.htm), [NOAA](https://montereybay.noaa.gov/sitechar/kelpfig1.html), [UCSB](https://news.ucsb.edu/2021/020182/dynamic-forest-floor)) | Tall kelp was there; `grass`, `fern`, `anemone`, `shells`, `pebbles` are the missing floor. Set them in dense patches, not evenly |
| Sea fans | One flat plane, several overlapping lobes, a lace so close it is nearly solid, with stout veins; purple to ochre ([gallery](https://commons.wikimedia.org/wiki/Category:Gorgonia_ventalina)) | `fan0`, `fan1`: a close lace with a lobed edge. Turn them across the current |
| Tube sponges | Knobbly pipes of unequal height that splay from one foot, dark inside, pale lip ([gallery](https://commons.wikimedia.org/wiki/Category:Aplysina_archeri)) | `tube0` yellow, `tube1` purple: the strongest colour spots, so use few |
| Wreck ribs | Broken at very different heights, leaning, the keel half under sand ([Helvetia](https://commons.wikimedia.org/wiki/Category:Helvetia_(ship,_1858))) | `ribs0` |
| Sea stacks, arches | A notch eaten into the foot; hard layers stick out, soft ones are cut back; an arch that falls leaves a stack ([Physical Geology 17.2](https://opentextbc.ca/physicalgeology2ed/chapter/17-2-landforms-and-coastal-erosion/)) | `stack0-2`, `arch0`: same layers as `shaders/sand.gdshader`, notch near the foot |
| Abzu | Iconic rather than realistic; kelp and fish move with the tide; reds fade with distance; too many leaves, fish and specks clutter the view ([GDC talk](https://gdcvault.com/play/1024409/Creating-the-Art-of-ABZ), [80.lv](https://80.lv/articles/gdc-2017-creating-the-art-of-abzu)) | Warm colours near the way, teal far off. Leave calm sand between the patches so that the way stays readable |
