"""Four Sauropelta designs to choose from. Same body in all of them, as the fossils show it (Carpenter 1984; Carpenter and Kirkland 1998); they differ only in the colors, which fossils do not tell us.
Painter: Krea 2 Turbo. Every picture is measured, because painters like to shorten tails.    usage: four_sauropelta.py [seeds] [NAME]   writes sauropelta/NAME_SEED.png"""
import os, sys
HERE = os.path.dirname(os.path.abspath(__file__)); sys.path.insert(0, HERE + '/../scale'); import painters as p
BODY = ("Scientifically accurate life reconstruction of the armored dinosaur Sauropelta edwardsorum, a nodosaurid ankylosaur from the Early Cretaceous, photographed as if alive. Exact side view, the animal faces right, the whole body from snout to tail tip is inside the picture with empty space around it. "
        "Pose: standing still on all four legs, weight on every leg, all four feet planted flat on the ground. The legs are short, thick and straight like pillars, with broad short feet and blunt hoof-like nails; the front legs are a little shorter than the hind legs, so the back is arched and highest over the hips. The body is wide, low and heavy like a tortoise on legs. "
        "Head: small, low and wedge shaped, pointing forward and a little down, with a narrow tapering snout ending in a toothless horny beak, a flat armored top of the head, a thick pointed triangular horn plate sticking out backwards at each rear corner of the head, and a small dark eye. Neck: short and thick. "
        "Its most striking feature, clearly visible: long sharp conical spikes of horn stick out from the sides of the neck and shoulders, in two rows on each side, the upper row pointing backwards and upwards, the lower row backwards and outwards, starting small behind the head and growing larger towards the shoulders, where the largest spike is about as long as the head. Two rows of low domed plates run along the top of the neck. "
        "Back: many crosswise rows of low oval keeled plates of bone covered in horn, with small bony pebbles between them, no spikes on the back. Over the hips a solid shield of tightly fitted domed plates, like the shell of a tortoise. "
        "Tail: very long, nearly half of the whole animal, thick where it leaves the hips and tapering evenly to a thin tip, perfectly straight and stiff, held level just above the ground, with a row of flat triangular plates pointing sideways along each side that get smaller towards the tip, ending in a simple narrow point. No club and no fin on the tail. "
        "Skin between the plates: fine pebbly scales. {0} "
        "Extreme close detail: every plate and spike is a separate piece of horn with a slightly glossy worn surface, small pebbly scales between them, dusty matte skin like a crocodile or a tortoise. Plain light grey studio background, flat ground, soft even daylight without hard shadows, sharp focus, real animal, museum-quality paleoart.")
SETS = {
    '1_rust': "Colors like its fossil relative Borealopelta: rich reddish brown back and plates, the sides fade to a paler sandy tan belly, the spikes are darker reddish brown horn with pale tips.",
    '2_forest': "Colors of a forest animal: dark olive brown back with faint darker mottling, grey green flanks, pale grey belly, the plates and spikes are dark grey horn.",
    '3_sand': "Colors of an animal of dry open land: warm sandy ochre body, each plate has a darker brown center and a pale rim, cream belly, the spikes are pale yellowish horn.",
    '4_ivory': "Bold colors: very dark umber brown body and plates, pale tan belly, the big neck and shoulder spikes are pale ivory horn that stands out clearly, and the side plates on the tail are ivory too.",
}
if __name__ == '__main__':
    os.makedirs(HERE + '/sauropelta', exist_ok=True); seeds = [int(x) for x in sys.argv[1].split(',')] if len(sys.argv) > 1 else [11, 12, 13]
    for name, detail in SETS.items():
        if len(sys.argv) > 2 and sys.argv[2] not in name: continue
        for s in seeds:
            im, sec = p.paint('krea', BODY.format(detail), s, size=(2304, 976), cut=True); im.save(HERE + '/sauropelta/%s_%d.png' % (name, s)); m = p.measure(im)
            print(name, s, im.size, '%d s' % sec, m, 'GOOD' if .38 <= m['tail'] <= .56 and len(m['feet']) >= 3 else '', flush=True)
