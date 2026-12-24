---
title: The Catalogue
verified_version: unreleased
verified_commit: unreleased
macos: "27.0.1"
status: draft
---

# The Catalogue

The Catalogue shows every drawing that comes with Staged, so you can see what a reel can be made from. To open it, choose **Window ▸ Catalogue** or press **⇧⌘C**.

## What the list on the left holds

- **House stock**: eleven people (Robin and Kit, a household of six, and a shopkeeper, a farmer and a cook), and ordinary drawings, such as cars, a sofa, a lamp post, a cat, a horse, a house front, shops and a barn, sorted into **Cast**, **Settings**, **Interiors** and **Animals**. You can use any of them in a reel of your own.
- **From reels**: stock drawings that reels you add bring with them, listed under the reel they came from. You can use these in your own reels too: copy the drawing's file from the reel file's `catalogue` folder into your own copy of the catalogue, as [Make your own reel](make-your-own-reel.html) describes. Until you add a reel, this part shows **No reels added yet**. A reel's own cast and named things stay inside that reel and never appear here.
- **The house productions**: the drawings of HouseStyle's productions, listed by production and kind. They are examples of the house style. Each belongs to its production, and a reel you make can't use them.

Stock drawings are marked with a tick and the words "use these in any reel you make". Examples are marked with an eye and the words "Examples of the house style".

## House stock, by kind

These pictures are drawn by Staged from house stock, with each drawing's name underneath. A name in brackets is a `variant`: another look of the same drawing. The ID to use in a reel is in the Catalogue window, under **Copy ID**.

### People and animals

Robin, a grown-up, in their plain clothes and four variants; Kit, a child, plain and in two variants; and a heron. Kit has a third variant, `CAP`, that shows no cap yet, so it isn't shown here.

![Robin five times, plain and in a dress, trousers, dark sleeves and stripes; Kit three times, plain, in a skirt and with a chevron; and a grey heron.](images/stock-people.png)

### A household

Six more people, made up for the house style and free to use in any reel: Alex and Jo, two parents; Sam, an older child; Pip, a little child; and Ada and Len, two grandparents. They aren't related to Robin and Kit. A ginger cat goes with them. None of them has a variant.

![Alex, Jo, Sam, Pip, Ada and Len standing in a row, from tallest to the small child Pip, and a ginger cat with a black tail tip.](images/stock-home-people.png)

### Rooms in a home

Twenty pieces for a living room, a kitchen, a bedroom, a bathroom and a basement. The armchair and the double bed are seats, so `sit` works on them. The framed picture, the bathroom mirror and the wall cupboard hang on a wall: give them a `y` above the floor. The sofa, the television, the kitchen table and chair, the chest of drawers and the rocking chair under **Furniture and things indoors** suit these rooms too.

![An armchair, a floor lamp, a rug, a bookcase, a framed picture, a kitchen stove, a sink unit, a fridge, a wall cupboard, a double bed, a wardrobe, a bedside table, a bath, a washbasin, a toilet, a bathroom mirror, a boiler, storage shelves, cardboard boxes and a washing machine.](images/stock-home-rooms.png)

### The house front

A two-storey house front, with a garden fence that has a gate. Its doorway is an empty dark opening, and the door is two separate drawings, **front door** (shut) and **front door open**. To put a door in, place one of them with its `x` 50 more than the house front's `x` and the same `y`. To open the door during a reel, end one scene with **front door** and start the next with **front door open**. The `LIT` variant lights the windows, for night.

![By day, the house front with its red front door shut in the doorway; at night, the house front with its windows lit and the door open; then the front door, the front door open and the garden fence on their own.](images/stock-home-front.png)

### Main Street and a farm

Three more people, made up for the house style: Ray, a shopkeeper; Meg, a farmer; and Ned, a cook. Four farm animals go with them: a horse, a cow, a sheep and a hen. None of them has a variant.

![Ray, Meg and Ned standing in a row, then a brown horse, a black-and-white cow, a sheep and a small brown hen.](images/stock-main-people.png)

Pieces for a grocer's shop and a cafe. Things that stand on a counter, such as the cash register and the coffee machine, take `on` with the counter's `id`, and `layer: 1`. The cafe chair is a seat, so `sit` works on it.

![Shop shelves, a produce stand, flour sacks, a shop counter with a cash register on it, a shopping basket, a cafe counter with a coffee machine on it, a cafe table and a cafe chair.](images/stock-main-shops.png)

Three shop fronts, a grocer's shop, a bakery and a cafe front, share one door, drawn shut (**shop door**) and open (**shop door open**). Place the door with the same `y` as the front, and its `x` 30 more than the front's for the grocer's shop, 300 more for the bakery, or 15 more for the cafe front. The church's doors work the same way: **church doors** or **church doors open**, with their `x` 150 more than the church's. The sign boards over the shops are blank: house drawings carry no words.

![The grocer's shop and the bakery, each with its shop door shut, and the cafe front with its door open; the church with its doors shut and with them open; then the shop door, shut and open, and the church doors, shut and open, on their own.](images/stock-main-street.png)

A barn, with its doors drawn shut (**barn doors**, `x` 128.55 more than the barn's) and open (**barn doors open**, `x` 181.4 more), and a farm cart. To stand a horse between the cart's shafts, place the horse with its `x` 146 more than the cart's, then **farm cart near shaft** with its `x` 165 more and `layer: 1`, all with the same `y`. The near shaft then lies over the horse's side. The cart can be driven, but the horse and the shaft don't go with it. Someone who boards the cart is hidden until they get off. For a grazing horse or cow, give the pose with its neck and head, as house stock's reel does: `{"name": "graze", "neck": 100, "head": -45}` for the horse and `{"name": "graze", "neck": 110, "head": -55}` for the cow. A plain `graze` turns their heads over. The sheep's plain `graze` is fine.

![The barn with its doors shut and with them open; the farm cart with a horse standing between its shafts, the farm cart alone and its near shaft alone; then a farm fence with a gate, a crop field, a haystack and a water trough.](images/stock-farm.png)

### Vehicles

Each of these can drive in a reel. The saloon car, the old car and the old taxi have two windows, the sports car and the two vans have one, and the old bicycle has none.

![A blue saloon car, a red sports car, a green 1920s car, the same car as a police car, a yellow 1920s taxi, a white 1920s van, the same van as an ambulance, a brown moving van and an old bicycle.](images/stock-vehicles.png)

### Street things

![A lamp post, unlit and lit, a fire hydrant, an ash can, a garbage can, milk bottles, a pram, a shopping cart and a crash barrier.](images/stock-street.png)

### Furniture and things indoors

A small thing with no variant, such as the crisp packet or the golf bag, can be picked up with `take`. A seat, such as a chair, the sofa or the swivel stool, can be sat on with `sit`.

![A sofa, a kitchen table, a kitchen chair, a rocking chair, an office chair, a swivel stool, a chest of drawers, an iron bedstead, a rolled mattress, a steamer trunk, a television, off and on, a glass desk, a computer bench, an equipment rack, a golf bag and a crisp packet.](images/stock-interiors.png)

House stock also has one crisp, too small to see here.

### Water, rock and bridges

![Reeds, a round raft, a landing stage, a rock ledge, a rock arch, a rope bridge, a broken rope bridge and a tunnel mouth.](images/stock-outdoors.png)

The tunnel mouth's ID starts `stock/interiors/`, not `stock/settings/`.

## The reels that come with Staged

*Plan 9 from Outer Space*, *Street Scene* and *Ethan Frome* each bring drawings of their own: their people, buildings and named things, such as Plan 9's flying saucer, Street Scene's brownstone and Ethan Frome's farmhouse. *Ethan Frome* has 21 people (Ethan, Mattie and Zeena young and older among them), a sorrel horse, 14 pieces for a farm kitchen, a parlour and a study, and 37 settings of a snowed-in village: houses and stores with snow on their roofs, spruces, an elm, a frozen pond, a snowy slope, two sleds, a cutter and a farm sleigh. They show in the Catalogue window under **The house productions**, as examples of the house style. They belong to those reels, so a reel you make can't use them.

## Look at one drawing

1. Click a drawing in the grid.

    You should see it larger on the right, with its name, its ID, its kind, its size in house units, and where it came from. A licence line appears only for a drawing that has one.

2. For a stock drawing, click **Copy ID**.

    You should see: the button reads **Copied**. The ID is now on the clipboard. A reel names each drawing by its ID, such as `stock/interiors/television`.

To use the ID, paste it into a reel as a drawing's `use`. **Write a house reel**, in [Make your own reel](make-your-own-reel.html), shows how, with a finished example.

## Find a drawing by name

1. Type part of a name in **Search by name** at the top of the window.

    You should see every drawing whose name matches, from all parts of the list, each under the group it belongs to.

2. To go back to the full list, clear the search field or click a group on the left.

The Catalogue only shows drawings. It doesn't add or remove reels or drawings.

Written for Staged after 1.0.0 (unreleased) on macOS 27.0.1.
