"""Four Tenontosaurus designs to choose from. Same body in all of them, as the skeletons show it; they differ only in what fossils do not tell us.
Painter: Krea 2 Turbo. Every picture is measured, because painters like to shorten tails.    usage: four_tenontosaurus.py [seeds] [NAME]   writes tenontosaurus/NAME_SEED.png"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + '/../scale'); import painters as p
BODY = ("Scientifically accurate life reconstruction of the dinosaur Tenontosaurus tilletti, an early ornithopod from the Early Cretaceous, photographed as if alive. Exact side view, the animal faces right, the whole body from snout to tail tip is inside the picture with empty space around it. "
        "Pose: standing completely still on all four legs like a resting cow, weight on every leg, all four feet planted flat on the ground, no foot is lifted. Both front legs are straight vertical columns with the hands flat on the ground, one front leg a small step ahead of the other, so that both are fully visible with a gap between them; the same for the hind legs. Body plan: the hind legs are long and powerful, the front legs are clearly shorter but thick and sturdy, so the back slopes gently down from the high hips to the shoulders. The hips are at the middle of the picture. "
        "Tail: enormous, much longer than the head, neck and body together, filling the entire left half of the picture and more, very deep and muscular where it leaves the hips, tapering evenly to a thin tip, perfectly straight and stiff, held horizontally in the air. "
        "Head: small compared with the body, rather deep and rectangular, pointing straight forward, with a large nostril, a short blunt toothless beak of dark horn at the front, smooth cheeks, closed mouth and a wide open round eye with a dark pupil. Short, slightly raised neck. "
        "Hands: five short separate fingers with small narrow claws. Feet: four toes. Skin: fine pebbly scales, no feathers, no frill, no crest on the head, no armor. {0} "
        "Extreme close detail of the skin: thousands of small separate pebbly scales, larger polygonal scales on the shins, fine wrinkles and folds at the joints, dusty matte surface like an elephant or a monitor lizard. Plain light grey studio background, flat ground, soft even daylight without hard shadows, sharp focus, real animal, museum-quality paleoart.")
SMOOTH = "Smooth outline along the back. "
SETS = {
    '1_forest': SMOOTH + "Colors of a forest animal: warm olive brown back, faint darker bands along the tail, cream belly and throat.",
    '2_plains': SMOOTH + "Colors of an antelope of the open plains: sandy reddish tan back, one dark chocolate stripe along the flank from shoulder to hip, clean white belly, dark brown bands on the tail, dark lower legs.",
    '3_river': SMOOTH + "Colors of a river animal: dark slate green back with irregular pale yellow green mottling like a monitor lizard, pale grey green belly, a patch of rusty orange skin on the throat.",
    '4_ridge': "A low soft ridge of skin runs along the middle of the neck and back and continues as a single row of small soft blunt points along the top of the tail. Colors: dark umber brown back, warm ochre flanks with broken dark vertical stripes, cream belly, the ridge is brick red.",
}
if __name__ == '__main__':
    os.makedirs(HERE + '/tenontosaurus', exist_ok=True); seeds = [int(x) for x in sys.argv[1].split(',')] if len(sys.argv) > 1 else [11, 12, 13]
    for name, detail in SETS.items():
        if len(sys.argv) > 2 and sys.argv[2] not in name: continue
        for s in seeds:
            im, sec = p.paint('krea', BODY.format(detail), s, size=(2304, 976), cut=True); im.save(HERE + '/tenontosaurus/%s_%d.png' % (name, s)); m = p.measure(im)
            print(name, s, im.size, '%d s' % sec, m, 'GOOD' if .5 <= m['tail'] <= .66 and len(m['feet']) >= 4 else '', flush=True)
