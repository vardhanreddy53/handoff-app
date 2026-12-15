// Model: Item, ItemCategory, ItemCondition, ItemStatus. Listing, keyword match, reopen (FR-8 to FR-14, FR-25, FR-41).

import '../../core/constants/app_constants.dart';
import '../../core/utils/money_utils.dart';
import 'ai_draft.dart';
import 'photo.dart';

/// Where an item is in its life (guide Section 6).
enum ItemStatus {
  /// Photos taken, not published yet. Only the seller sees it.
  draft,

  /// Published, with no accepted request. Everyone at the address sees it.
  available,
  /// The seller accepted a request. Only that buyer and the seller see it (FR-18).
  accepted,
  /// The buyer says the advance is sent; the seller checks (FR-21).
  advancePending,
  /// The advance was confirmed, or not needed. Details are locked (FR-11).
  sold,
  /// The buyer checked it on move-in day (FR-26).
  checked,
  /// The handoff for this item is done (FR-28).
  completed,

  /// Unsold at the seller's move-out (FR-25).
  expired,

  /// Hidden after a report, until it is reviewed (FR-31).
  hidden,

  /// Removed by the seller (FR-11).
  removed;

  /// The status stored as [name], or [draft] if it is missing or unknown.
  static ItemStatus fromName(String? name) => values.firstWhere((s) => s.name == name, orElse: () => draft);
}

/// What kind of item it is.
enum ItemCategory {
  /// Beds, bunk beds, bed frames, and headboards.
  bed('Bed'),
  /// Mattresses.
  mattress('Mattress'),
  /// Desks.
  desk('Desk'),
  /// Chairs, armchairs, and stools.
  chair('Chair'),
  /// Sofas, couches, futons, and loveseats.
  sofa('Sofa'),
  /// Tables, coffee tables, and nightstands.
  table('Table'),
  /// Dressers, cabinets, and wardrobes.
  dresser('Dresser'),
  /// Shelves and bookcases.
  shelving('Shelving'),
  /// Lamps and light fixtures.
  lighting('Lighting'),
  /// Air conditioners.
  airConditioner('Air conditioner'),
  /// Fans, including ceiling fans.
  fan('Fan'),
  /// Fridges, microwaves, kettles, TVs, and other appliances.
  appliance('Appliance'),
  /// Dishes, cups, pans, and cutlery.
  kitchenware('Kitchenware'),
  /// Mirrors, rugs, curtains, plants, and other decoration.
  decor('Decor'),
  /// Anything else. The seller types what it is in [Item.otherCategory].
  other('Other');

  const ItemCategory(this.label);

  /// The words shown for this category, for example "Air conditioner".
  final String label;

  /// The category stored as [name], or null if there is none.
  static ItemCategory? fromName(String? name) {
    for (final c in values) {
      if (c.name == name) return c;
    }
    return null;
  }
}

/// How worn an item is, picked by the seller.
enum ItemCondition {
  /// Hardly used.
  likeNew('Like new'),
  /// Some signs of use.
  good('Good'),
  /// Clearly used, but works.
  fair('Fair');

  const ItemCondition(this.label);

  /// The words shown for this condition, for example "Like new".
  final String label;

  /// The condition stored as [name], or null if there is none.
  static ItemCondition? fromName(String? name) {
    for (final c in values) {
      if (c.name == name) return c;
    }
    return null;
  }
}

/// The first thing still missing before an item can be published.
enum PublishBlocker { noPhotos, unconfirmedFields, noTitle, noCategory, noOtherCategory, noCondition, noPrice }

/// One thing a seller is leaving behind, for sale or free (FR-8 to FR-11).
/// Stored in `items/{id}`.
///
/// [category], [condition], and [priceCents] stay null on a draft until the
/// seller sets them; a published item always has all three. [priceCents] is 0
/// when [isFree]. The vision model never sets a price (FR-10).
///
/// When [category] is Other, [otherCategory] says what kind of item it is,
/// in the seller's words ("Bike", "Printer").
///
/// [unitLabel] is copied from the seller's Handoff so list tiles need no extra reads.
class Item {
  /// Creates an item. A new item starts as a draft.
  Item({
    required this.id,
    required this.sellerId,
    required this.sellerHandoffId,
    required this.addressId,
    required this.unitId,
    required this.expiresAt,
    required this.createdAt,
    DateTime? updatedAt,
    this.unitLabel = '',
    this.title = '',
    this.category,
    this.otherCategory = '',
    this.condition,
    this.description = '',
    this.priceCents,
    this.isFree = false,
    List<Photo>? photos,
    this.aiDraft,
    this.status = ItemStatus.draft,
    this.acceptedRequestId,
    this.acceptedBuyerId,
    this.dealId,
    this.publishedAt,
  })  : photos = photos ?? [],
        updatedAt = updatedAt ?? createdAt;

  /// Most photos per item (FR-8).
  static const int maxPhotos = AppConstants.maxPhotosPerItem;
  /// Most characters in a title.
  static const int maxTitleLength = 60;
  /// Most characters in a description.
  static const int maxDescriptionLength = 500;
  /// Most characters in [otherCategory].
  static const int maxOtherCategoryLength = 30;

  /// The item's document id.
  final String id;
  /// The seller's user id.
  final String sellerId;
  /// The id of the seller's moving-out handoff.
  final String sellerHandoffId;
  /// The id of the seller's address. Only users at this address see the item.
  final String addressId;
  /// The id of the seller's unit.
  final String unitId;
  /// The seller's unit, for example "Unit 1".
  final String unitLabel;
  /// The item's name, up to [maxTitleLength] characters.
  String title;
  /// What kind of item it is. Null on a draft until set.
  ItemCategory? category;

  /// What kind of item it is, typed by the seller when [category] is Other.
  /// Empty for every other category.
  String otherCategory;
  /// How worn it is. Null on a draft until set.
  ItemCondition? condition;
  /// The seller's description, up to [maxDescriptionLength] characters.
  String description;
  /// The asking price in cents. 0 when free, null on a draft until set.
  int? priceCents;
  /// True when the seller gives the item away.
  bool isFree;
  /// The item's photos, up to [maxPhotos]. Use [sortedPhotos] for strip order.
  final List<Photo> photos;
  /// What the vision model drafted from the photos. Null until it runs.
  AiDraft? aiDraft;
  /// Where the item is in its life.
  ItemStatus status;
  /// The request the seller accepted. Null when none is accepted.
  String? acceptedRequestId;

  /// The buyer of the accepted request. Security rules let only this buyer
  /// and the seller see the item while it is accepted or sold (FR-18).
  String? acceptedBuyerId;
  /// The deal for the accepted request. Null when none is accepted.
  String? dealId;

  /// The seller's move-out time. Unsold items expire then (FR-25). Browse sorts by it as the "move-out date".
  DateTime expiresAt;
  /// When the draft was created.
  final DateTime createdAt;
  /// When the item last changed.
  DateTime updatedAt;

  /// The "date listed" Browse sorts by (FR-17).
  DateTime? publishedAt;

  /// Photos in strip order. The first is the cover.
  List<Photo> get sortedPhotos => [...photos]..sort((a, b) => a.order.compareTo(b.order));

  /// The cover photo's URL, or null when there are no photos.
  String? get coverUrl => photos.isEmpty ? null : sortedPhotos.first.url;

  /// "Free", "$40", or empty while no price is set.
  String get priceLabel => MoneyUtils.priceLabel(priceCents, isFree: isFree);

  /// "Desk", or what the seller typed for Other ("Bike"). Empty while no category is set.
  String get categoryLabel {
    if (category == ItemCategory.other && otherCategory.trim().isNotEmpty) return otherCategory.trim();
    return category?.label ?? '';
  }

  /// Not published yet.
  bool get isDraft => status == ItemStatus.draft;

  /// Published, with no accepted request.
  bool isAvailable() => status == ItemStatus.available;

  /// Sold and later: price and details can no longer change (FR-11).
  bool isLocked() => const {ItemStatus.sold, ItemStatus.checked, ItemStatus.completed}.contains(status);

  /// Whether the seller can still change it: a draft, or a listing with no
  /// accepted request. While a deal is pending the price is fixed by the deal;
  /// if it falls through, the item is editable again (FR-11).
  bool get isEditable => status == ItemStatus.draft || status == ItemStatus.available;

  /// A request was accepted and the deal isn't sold yet.
  bool get hasPendingDeal => status == ItemStatus.accepted || status == ItemStatus.advancePending;

  /// Expired, or the seller's move-out time has passed at [now].
  bool isExpired(DateTime now) => status == ItemStatus.expired || !now.isBefore(expiresAt);

  /// Fields the seller still has to confirm before publishing (FR-9).
  int get unconfirmedCount => aiDraft?.unconfirmedCount() ?? 0;

  /// The first thing still missing before publishing, or null when the item is ready.
  PublishBlocker? publishBlocker() {
    if (photos.isEmpty) return PublishBlocker.noPhotos;
    if (unconfirmedCount > 0) return PublishBlocker.unconfirmedFields;
    if (title.trim().isEmpty) return PublishBlocker.noTitle;
    if (category == null) return PublishBlocker.noCategory;
    if (category == ItemCategory.other && otherCategory.trim().isEmpty) return PublishBlocker.noOtherCategory;
    if (condition == null) return PublishBlocker.noCondition;
    if (!isFree && priceCents == null) return PublishBlocker.noPrice;
    return null;
  }

  /// Whether nothing is missing before publishing.
  bool canPublish() => publishBlocker() == null;

  /// Makes the item visible to everyone at the address.
  void publish(DateTime now) {
    if (!canPublish()) throw StateError('Item is not ready to publish: ${publishBlocker()!.name}');
    status = ItemStatus.available;
    publishedAt = now;
    updatedAt = now;
  }

  /// Fills empty fields from a fresh AI draft. Anything the seller already typed is kept.
  void applyDraft(AiDraft draft) {
    aiDraft = draft;
    if (draft.recognitionFailed) return;
    final t = draft.field(AiDraft.titleField);
    final c = draft.field(AiDraft.categoryField);
    final d = draft.field(AiDraft.descriptionField);
    if (t != null) title = t.value();
    if (c != null) category = ItemCategory.fromName(c.value()) ?? ItemCategory.other;
    if (d != null) description = d.value();
  }

  /// "Looks right" on an AI field.
  void confirmField(String name) => aiDraft?.field(name)?.confirm();

  /// Sets the title. If the AI drafted it, this counts as editing that field.
  void setTitle(String value) {
    title = value;
    aiDraft?.field(AiDraft.titleField)?.edit(value);
  }

  /// Choosing any category but Other clears [otherCategory].
  void setCategory(ItemCategory value) {
    category = value;
    if (value != ItemCategory.other) otherCategory = '';
    aiDraft?.field(AiDraft.categoryField)?.edit(value.name);
  }

  /// What kind of item it is, for Other. Ignored for any other category.
  void setOtherCategory(String value) {
    if (category == ItemCategory.other) otherCategory = value;
  }

  /// Sets the description. If the AI drafted it, this counts as editing that field.
  void setDescription(String value) {
    description = value;
    aiDraft?.field(AiDraft.descriptionField)?.edit(value);
  }

  /// Sets how worn the item is.
  void setCondition(ItemCondition value) => condition = value;

  /// Sets the price, or clears it when the seller's input isn't a price yet.
  void updatePrice(int? cents) {
    priceCents = cents;
    isFree = false;
  }

  /// The "Free" toggle. Turning it off clears the price, so the seller must set one (FR-10).
  void setFree(bool free) {
    isFree = free;
    priceCents = free ? 0 : null;
  }

  /// Sets the title, category, condition, and description at once.
  void updateDetails(String title, ItemCategory category, ItemCondition condition, String description) {
    setTitle(title);
    setCategory(category);
    setCondition(condition);
    setDescription(description);
  }

  /// Adds a photo at the end of the strip. Throws if the item already has [maxPhotos].
  void addPhoto(Photo photo) {
    if (photos.length >= maxPhotos) throw StateError('An item has at most $maxPhotos photos');
    photo.order = photos.isEmpty ? 0 : sortedPhotos.last.order + 1;
    photos.add(photo);
  }

  /// Removes the photo with [photoId], if there is one.
  void removePhoto(String photoId) => photos.removeWhere((p) => p.id == photoId);

  /// Puts the photos in the given order. Ids not on the item are ignored.
  void reorderPhotos(List<String> photoIds) {
    for (final photo in photos) {
      final index = photoIds.indexOf(photo.id);
      photo.order = index < 0 ? photoIds.length + photo.order : index;
    }
  }

  /// The seller accepted a request: hidden from everyone else (FR-18).
  void markAccepted({required String requestId, required String buyerId, required String dealId, required DateTime now}) {
    if (!isAvailable()) throw StateError('Only an available item can be accepted');
    status = ItemStatus.accepted;
    acceptedRequestId = requestId;
    acceptedBuyerId = buyerId;
    this.dealId = dealId;
    updatedAt = now;
  }

  /// The buyer says the advance is sent; waiting for the seller to check (FR-21).
  void markAdvancePending(DateTime now) {
    status = ItemStatus.advancePending;
    updatedAt = now;
  }

  /// The advance was confirmed, or not needed: the item is the buyer's (FR-21).
  void markSold(DateTime now) {
    status = ItemStatus.sold;
    updatedAt = now;
  }

  /// Checked by the buyer on move-in day (FR-26).
  void markChecked(DateTime now) {
    status = ItemStatus.checked;
    updatedAt = now;
  }

  /// The handoff for this item is done (FR-28).
  void markCompleted(DateTime now) {
    status = ItemStatus.completed;
    updatedAt = now;
  }

  /// The deal fell through: available to everyone at the address again (FR-20, FR-42).
  void reopen(DateTime now) {
    status = ItemStatus.available;
    acceptedRequestId = null;
    acceptedBuyerId = null;
    dealId = null;
    updatedAt = now;
  }

  /// Unsold at the seller's move-out (FR-25).
  void expire(DateTime now) {
    status = ItemStatus.expired;
    acceptedRequestId = null;
    acceptedBuyerId = null;
    dealId = null;
    updatedAt = now;
  }

  /// The seller takes the item down (FR-11).
  void remove(DateTime now) {
    status = ItemStatus.removed;
    updatedAt = now;
  }

  /// Search on Browse: the keyword in the title, the category (or what the
  /// seller typed for Other), or the description (FR-41).
  bool matchesKeyword(String keyword) {
    final k = keyword.trim().toLowerCase();
    if (k.isEmpty) return true;
    return title.toLowerCase().contains(k) ||
        (category?.label.toLowerCase().contains(k) ?? false) ||
        otherCategory.toLowerCase().contains(k) ||
        description.toLowerCase().contains(k);
  }

  /// A separate copy, so an edit screen can change it without touching the original.
  Item copy() => Item.fromMap(id, toMap());

  /// The Firestore fields for this item.
  Map<String, dynamic> toMap() => {
        'sellerId': sellerId,
        'sellerHandoffId': sellerHandoffId,
        'addressId': addressId,
        'unitId': unitId,
        'unitLabel': unitLabel,
        'title': title,
        'category': category?.name,
        'otherCategory': otherCategory,
        'condition': condition?.name,
        'description': description,
        'priceCents': priceCents,
        'isFree': isFree,
        'photos': [for (final p in sortedPhotos) p.toMap()],
        'aiDraft': aiDraft?.toMap(),
        'status': status.name,
        'acceptedRequestId': acceptedRequestId,
        'acceptedBuyerId': acceptedBuyerId,
        'dealId': dealId,
        'expiresAt': expiresAt,
        'createdAt': createdAt,
        'updatedAt': updatedAt,
        'publishedAt': publishedAt,
      };

  /// Reads an item stored under [id].
  factory Item.fromMap(String id, Map<String, dynamic> data) {
    DateTime? date(String key) => (data[key] as DateTime?)?.toUtc();
    final aiDraft = data['aiDraft'];
    return Item(
      id: id,
      sellerId: data['sellerId'] as String? ?? '',
      sellerHandoffId: data['sellerHandoffId'] as String? ?? '',
      addressId: data['addressId'] as String? ?? '',
      unitId: data['unitId'] as String? ?? '',
      unitLabel: data['unitLabel'] as String? ?? '',
      title: data['title'] as String? ?? '',
      category: ItemCategory.fromName(data['category'] as String?),
      otherCategory: data['otherCategory'] as String? ?? '',
      condition: ItemCondition.fromName(data['condition'] as String?),
      description: data['description'] as String? ?? '',
      priceCents: (data['priceCents'] as num?)?.toInt(),
      isFree: data['isFree'] as bool? ?? false,
      photos: [
        for (final p in (data['photos'] as List?) ?? const []) Photo.fromMap(Map<String, dynamic>.from(p as Map)),
      ],
      aiDraft: aiDraft is Map ? AiDraft.fromMap(Map<String, dynamic>.from(aiDraft)) : null,
      status: ItemStatus.fromName(data['status'] as String?),
      acceptedRequestId: data['acceptedRequestId'] as String?,
      acceptedBuyerId: data['acceptedBuyerId'] as String?,
      dealId: data['dealId'] as String?,
      expiresAt: date('expiresAt') ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      createdAt: date('createdAt') ?? DateTime.fromMillisecondsSinceEpoch(0, isUtc: true),
      updatedAt: date('updatedAt'),
      publishedAt: date('publishedAt'),
    );
  }
}
