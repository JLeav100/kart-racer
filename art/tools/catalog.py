"""Every visual the game needs, in one list.

status:
  batch1  -> 2D concept made now (Meshy text-to-image)
  later   -> needs a design first (future tracks), or is made after approval
  code    -> drawn by the game itself (effects, HUD text); not a Meshy job
Run:  python3 art/tools/catalog.py   (writes art/catalog.json)
"""
import json, os

STYLE = (" Stylized 3D render in the look of a modern family animated film: clean smooth shapes, "
         "soft studio lighting, gentle rim light, bright saturated colors, friendly and cute, chunky readable "
         "silhouette, high quality. Single subject centered on a plain light grey background, whole subject in "
         "view, three-quarter front angle, no text, no logos, no watermark.")

def A(cat, id, name, what, prompt=None, status='batch1', aspect='1:1', style=True):
    return dict(category=cat, id=id, name=name, what=what,
                prompt=(prompt + (STYLE if style else '')) if prompt else None,
                status=status, aspect=aspect)

CHAR = 'characters'
C = [
 A(CHAR,'robot','Robot','Racer. Friendly silver-blue robot.',
   'Original cartoon robot racer character for a family kart racing game: friendly rounded silver-blue robot with a yellow antenna ball, big glowing amber eyes on a dark visor, small gear emblem on the chest, short stubby arms and legs, full body standing pose.'),
 A(CHAR,'alien','Alien','Racer. Little green alien.',
   'Original cartoon alien racer character for a family kart racing game: small round lime-green alien with three big glossy black eyes, two wobbly antennae with purple tips, wearing a purple space suit with a silver belt, cheerful grin, full body standing pose.'),
 A(CHAR,'ghost','Ghost','Racer. Cute floaty ghost.',
   'Original cartoon ghost racer character for a family kart racing game: cute soft white floating ghost with a wavy tail, rosy cheeks, big friendly eyes, wearing light-blue racing goggles pushed up on its head and a small pale blue scarf, glowing faintly, full body.'),
 A(CHAR,'cowboy','Cowboy','Racer. Cheerful cowboy.',
   'Original cartoon cowboy racer character for a family kart racing game: cheerful young cowboy with a big brown hat, red bandana, tan vest over a blue checked shirt, jeans and boots, golden star badge, big smile, full body standing pose.'),
 A(CHAR,'cowgirl','Cowgirl','Racer. Cowgirl in pink and white.',
   'Original cartoon cowgirl racer character for a family kart racing game: confident cowgirl with a pink hat, long braided auburn hair, white fringed jacket, pink boots with stars, holding nothing, big grin, full body standing pose.'),
 A(CHAR,'frankie','Frankie','Racer. Our own friendly patchwork monster (not the classic movie look).',
   'Original cartoon friendly patchwork monster racer character for a family kart racing game: tall lanky gentle giant with smooth pale sage-green skin (not furry, no fur), messy bright orange hair, one neat line of cute stitches across his forehead, a too-small brown tweed jacket with mismatched patched elbows, rolled-up jeans, big clunky boots, a tiny copper lightning-rod antenna on top of his head, warm goofy smile. Not a flat-top head, no neck bolts, not based on any movie or cartoon monster. Full body standing pose.'),
 A(CHAR,'bride','Bride','Racer. Frankie\'s patchwork bride, our own design.',
   'Original cartoon patchwork monster bride racer character for a family kart racing game: cheerful lady monster with pale lavender skin, curly dark hair in a round bun with a crown of little flowers and a short veil, lace dress with colorful stitched patches, pink sneakers, sweet smile. Not tall swirled hair, no lightning streak, not based on any movie. Full body standing pose.'),
 A(CHAR,'angel','Angel','Racer. Little angel with wings and halo.',
   'Original cartoon angel racer character for a family kart racing game: small joyful angel kid with fluffy white feather wings, a glowing golden halo, curly blonde hair, cream robe with a gold belt, sporty sneakers, full body standing pose.'),
 A(CHAR,'chicken','Chicken','Racer. Plucky white chicken.',
   'Original cartoon chicken racer character for a family kart racing game: plucky round white chicken with a bright red comb, orange beak and feet, big determined eyes, wearing a tiny red racing scarf, full body standing pose.'),
 A(CHAR,'banana','Banana','Racer. A banana with a face.',
   'Original cartoon banana racer character for a family kart racing game: a standing ripe yellow banana with a happy face, little arms and legs, brown stem on top like a tuft of hair, wearing tiny white racing gloves, full body.'),
 A(CHAR,'batsy','Batsy (rescue bat)','Helper. Carries you back to the road when you fall off.',
   'Original cartoon helper bat character for a family kart racing game: cute round dark purple bat with big glowing yellow eyes, wide flappy wings spread, tiny fangs in a friendly smile, wearing a little rescue badge, flying pose.'),
]

VEH = 'vehicles'
V = [
 A(VEH,'kart','Go-Kart','Vehicle. Balanced. Body gets each racer\'s color in the game.',
   'Original cartoon go-kart vehicle for a family kart racing game, no driver: small open-wheel kart with chunky rounded white body panels and teal accent stripes, big soft tires, a padded empty seat, small rear spoiler, twin exhaust pipes, front bumper.'),
 A(VEH,'bike','Motorcycle','Vehicle. Fast turning, lighter.',
   'Original cartoon motorcycle for a family kart racing game, no rider: chunky rounded sport motorbike with white body panels and teal accent stripes, fat tires, round headlight, small windscreen, empty seat.'),
 A(VEH,'saucer','Alien Ship','Vehicle. Hovers, handles differently.',
   'Original cartoon alien hover ship vehicle for a family kart racing game, no pilot: small round flying saucer with a glass bubble cockpit that is open and empty, white and teal rim with glowing lime-green lights, three short landing fins, hovering slightly.'),
]

ITM = 'items'
I = [
 A(ITM,'item-box','Item Crystal','Pickup on the road. Drive through it to get a random item.',
   'Original pickup object for a family kart racing game: a floating faceted glowing crystal gem, purple and gold, with a small sparkling star shape glowing inside, little sparkles around it. Not a cube, no question mark.'),
 A(ITM,'rocket','Rocket Boost','Item: a short burst of speed.',
   'Original power-up item for a family kart racing game: a small chunky cartoon rocket booster, red and white with a yellow nose cone, bright orange flame puffing from the back.'),
 A(ITM,'shield','Bubble Shield','Item: you can\'t be slowed for a few seconds.',
   'Original power-up item for a family kart racing game: a big shimmering soap-bubble force field sphere with rainbow sheen and a glowing star in the center, sparkles on the surface.'),
 A(ITM,'trex','T-Rex Stomp','Item: a T-rex runs up and stomps the race leader.',
   'Original cartoon T-rex for a family kart racing game: chunky friendly-but-mighty orange-green dinosaur mid-stomp with one big foot raised, tiny arms, roaring playfully with a big toothy grin, full body.'),
 A(ITM,'swap','Swap','Item: trade places with the racer just ahead.',
   'Original power-up item for a family kart racing game: a glowing magic swirl portal ring, blue and pink, with two curved arrows chasing each other around it in a circle.'),
 A(ITM,'lasso','Lasso','Item: rope the racer ahead and yank them back behind you.',
   'Original power-up item for a family kart racing game: a coiled cowboy lasso rope, tan braided rope with a big open loop, a little gold buckle, motion swoosh lines.'),
 A(ITM,'oil-slick','Oil Slick','Item: drop it behind you; racers who hit it spin out.',
   'Original hazard object for a family kart racing game: a splat-shaped puddle of shiny black oil with a rainbow sheen and a few droplets, lying flat on the ground, seen from a high three-quarter angle.'),
 A(ITM,'boost-pad','Boost Pad','On the road: a short burst of speed.',
   'Original road boost pad for a family kart racing game: a flat rectangular glowing panel set into the road with three bright yellow and cyan chevron arrows pointing forward, seen from a high three-quarter angle.'),
]

UI = 'ui'
U = [
 A(UI,'logo','Leavitt Lanes logo','Title screen and start arch.',
   'Game logo for a family kart racing game, the words "Leavitt Lanes" in big bold rounded bubbly letters, orange and yellow with a thick dark purple outline, a checkered flag and a curving road swoosh behind the words, a few stars, clean vector style, centered on a plain white background, no other text.',
   aspect='16:9', style=False),
 A(UI,'icons-items','Item icons (HUD)','The item you are holding, shown in your corner of the screen. Made from the approved item art.', status='later'),
 A(UI,'portraits','Racer portraits','Character select cards and position list. Made from the approved racer art.', status='later'),
 A(UI,'title-bg','Title screen background','Menu backdrop with all the racers.', status='later'),
 A(UI,'minimap','Mini map','Track outline with racer dots at the bottom of the screen. Drawn by the game from the track shape.', status='code'),
 A(UI,'hud-text','Place, lap and timer','1st/2nd, Lap 2/3, countdown lights, P1-P4 tags. Drawn by the game with the logo font.', status='code'),
]

HH = 'creakwood-manor'
H = [
 A(HH,'manor','Creakwood Manor (outside)','The big house on the hill. The road drives in through its mouth-shaped front door.',
   'Original spooky but cute cartoon haunted mansion for a family racing game: crooked purple-grey wooden manor with pointy roofs, a tall clock tower, glowing yellow windows, the big front door shaped like a grinning mouth with wooden teeth and two round attic windows as eyes, twilight purple sky.', aspect='16:9'),
 A(HH,'start-arch','Start / finish arch','Over the start line, with the logo.',
   'Original start and finish arch for a family kart racing game on a haunted track: a wide arch made of twisted dark wood and stone pillars topped with carved pumpkins, glowing lanterns hanging from it, a checkered banner across the top with no text.', aspect='16:9'),
 A(HH,'jack-o-lantern','Hopping Jack-o\'-Lantern','Hazard in the Pumpkin Patch. Bounces; bumps you sideways.',
   'Original cartoon jack-o\'-lantern hazard for a family racing game: big round orange pumpkin with a cheeky carved grin and glowing yellow eyes, a curly green vine stem, mid-hop with a little bounce squash.'),
 A(HH,'pumpkin-patch','Pumpkins and hay bales','Scenery on the Pumpkin Patch hills.',
   'Original cartoon scenery props for a family racing game: a small group of assorted little orange pumpkins of different sizes next to two square golden hay bales.'),
 A(HH,'armchair','Musical Armchair','Hazard in the ballroom. Scoots around in circles.',
   'Original cartoon haunted armchair for a family racing game: tall plush red velvet wingback armchair with gold trim, little curled wooden legs, two cute sleepy eyes on the backrest, a few musical notes floating around it.'),
 A(HH,'chandelier','Chandelier','Swings over the ballroom.',
   'Original cartoon haunted chandelier for a family racing game: big round brass chandelier with curly arms, glowing candle flames, a few cobwebs, hanging from a chain.'),
 A(HH,'portrait','Portrait with following eyes','Lines the Peekaboo Gallery. The eyes follow you.',
   'Original cartoon spooky portrait for a family racing game: an ornate gold picture frame holding a painting of a funny old mustached gentleman with big white eyes looking sideways, dark green background in the painting.', aspect='3:4'),
 A(HH,'peekaboo-ghost','Peekaboo Ghost','Pops out of the gallery walls.',
   'Original cartoon ghost for a family racing game: playful white sheet ghost peeking out with hands up saying boo, big oval eyes, open happy mouth, slightly see-through glow.'),
 A(HH,'tower-gears','Cuckoo Tower core','Inside the tower: giant turning gears and a pendulum.',
   'Original cartoon clockwork interior for a family racing game: a tall round wooden tower core covered in giant brass gears of different sizes with amber glowing teeth, a big swinging pendulum, a small cuckoo door, deep blue night light.', aspect='3:4'),
 A(HH,'clock-face','Tower clock face','Big clock on the outside of the tower. Turns red on the last lap.',
   'Original cartoon haunted clock face for a family racing game: a big round clock face with curly black hands, Roman-style bumps instead of numbers, a carved wooden frame with little bat wings on the sides, glowing cream face.'),
 A(HH,'cuckoo','Ghost Cuckoo','Shoots out of the tower and yells "cuck-BOO!".',
   'Original cartoon ghost cuckoo bird for a family racing game: glowing pale blue see-through cuckoo bird with a big orange beak wide open, round surprised eyes, on a wooden spring arm coming out of a little clock door.'),
 A(HH,'attic-props','Attic props','The Rocking Attic: old trunks, a rocking chair, bare light bulbs.',
   'Original cartoon attic props set for a family racing game: an old wooden steamer trunk with brass corners, a creaky rocking chair, and two hanging bare light bulbs glowing warm, a few cobwebs, arranged together.'),
 A(HH,'chimney','Chimney with smoke','On the roof ridge before the Big Leap.',
   'Original cartoon crooked brick chimney for a family racing game, purple-red bricks, puffing round curly grey smoke clouds.', aspect='3:4'),
 A(HH,'boo-moon','Boo Moon','A giant smiling ghost moon you jump toward.',
   'Original cartoon full moon with a friendly spooky ghost face, big black oval eyes and a little round smiling mouth, glowing pale white, soft glow halo, on a dark navy night sky with a few stars.'),
 A(HH,'banister-bridge','Banister Bridge','Stone bridge that carries the road over the start line.',
   'Cute cartoon stone bridge prop for a family video game: a wide arched bridge of rounded mossy grey stones, a polished wooden railing on top, small warm orange lamps on short posts along the railing, seen from the side.', aspect='16:9'),
 A(HH,'popping-grave','Popping Gravestone','Hazard: pops up out of the road.',
   'Original cartoon gravestone for a family racing game: a rounded grey tombstone with a cartoon face and a goofy surprised expression, cracks and a little moss, a pile of dirt bursting around its base as it pops up.'),
 A(HH,'gravestones','Graveyard props','Gravestone "spectators" and the iron fence.',
   'Original cartoon graveyard props for a family racing game: three cute crooked grey gravestones of different shapes and a short section of curly black iron fence with pointy tops.'),
 A(HH,'spooky-tree','Spooky tree','Hundreds line the track.',
   'Original cartoon spooky tree for a family racing game: twisted dark brown trunk, bare curly branches, a few purple leaves, a knothole that looks like a sleepy face.', aspect='3:4'),
 A(HH,'lantern-post','Lantern post','Lines the outdoor road.',
   'Cute cartoon street lamp prop for a family video game: a tall dark iron lamp post with a curly swirl top, its lamp is a small glowing orange pumpkin with a smiling carved face.', aspect='3:4'),
 A(HH,'wisp','Will-o\'-Wisp','Glowing blue spirits over the bog. Drive through for a little boost.',
   'Original cartoon will-o\'-wisp for a family racing game: a glowing blue-white flame spirit orb with a tiny happy face and a wispy curling tail, sparkles around it.'),
 A(HH,'mausoleum','Mausoleum','Stone tomb on an island in the bog (future secret shortcut).',
   'Original cartoon mausoleum for a family racing game: a small grey stone tomb with columns, a pointy roof, a glowing green doorway, on a little grassy island with reeds and murky green water.'),
 A(HH,'ghost-crowd','Ghost crowd','Ghost fans cheering in the grandstand.',
   'Original cartoon ghost fans for a family racing game: a small crowd of five cute white ghosts cheering, waving tiny pennant flags, sitting on a dark wooden grandstand bench.', aspect='16:9'),
]

FUT = []
for theme, track, props in [
  ('cowboy', 'Cowboy / Western track', 'saloon, water tower, cactus, rock arches, mine cart tunnel, tumbleweed hazard, train, cattle, windmill'),
  ('zombie', 'Zombie track', 'zombie spectators, spooky town, school bus, junkyard, zombie hand hazard, broken fences'),
  ('dinosaur', 'Dinosaur track', 'volcano, jungle plants, giant eggs, dinosaurs (long-neck, triceratops), lava hazard, rope bridge, fossils'),
]:
    FUT.append(A('future-tracks', theme, track, 'Props come from the track design first. Likely: ' + props + '.', status='later'))

OTHER = 'made-in-code'
O = [
 A(OTHER,'effects','Effects','Drift sparks, boost flames, smoke, splashes, confetti, item crystal sparkle. Made with game particles.', status='code'),
 A(OTHER,'road','Road, walls and ground','The road surface, curbs, walls, roofs and grass are built by the game from the track shape; we can add textures later.', status='code'),
 A(OTHER,'sky','Sky and lighting','Fog, sky color and room lighting are set per section in the game.', status='code'),
]

ALL = C + V + I + U + H + FUT + O
if __name__ == '__main__':
    out = os.path.join(os.path.dirname(__file__), '..', 'catalog.json')
    json.dump(ALL, open(out, 'w'), indent=1)
    b = [a for a in ALL if a['status']=='batch1']
    print(len(ALL), 'entries;', len(b), 'to generate now ->', 3*len(b), 'credits')
