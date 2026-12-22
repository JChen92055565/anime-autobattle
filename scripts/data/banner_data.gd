class_name BannerData
extends Resource
## A summon banner. Lives in res://data/banners/. Every banner shows up in the
## Summon menu, sorted by `order`.

@export var id: String = ""
@export var display_name: String = "Banner"
@export_multiline var description: String = ""
@export var order: int = 0
@export var active: bool = true
@export_enum("Gold", "Gems") var currency: int = 0
@export var cost_single: int = 100
@export var cost_ten: int = 900
## Only offer x10 pulls (no x1 button).
@export var ten_only: bool = false
## Every x10 pull contains at least one fighter of this rarity or better.
@export_enum("None:-1", "Rare:0", "Epic:1", "Legendary:2", "Mythic:3") var guarantee_in_ten: int = -1
## Rate-up fighters. When a pull lands on a featured fighter's rarity, it is
## that fighter `featured_share` of the time.
@export var featured: Array[FighterData] = []
@export_range(0.0, 1.0) var featured_share: float = 0.5
## Optional custom odds in percent [Rare, Epic, Legendary, Mythic, Secret].
## Leave empty to use the standard odds in rarity.gd.
@export var rarity_weights: Array[float] = []
@export var accent: Color = Color(0.95, 0.55, 0.2)
