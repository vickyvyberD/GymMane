enum NeedGroup { allergy, intolerance, diet, joints, health, moving, cycle, mind }

class Need {
  const Need({
    required this.id,
    required this.group,
    this.parent,
    this.avoid = const {},
    this.caution = const {},
    this.prefer = const {},
    this.contains = const {},
    this.maybe = const {},
    this.diet,
    this.contained = const {},
    this.check = const {},
    this.askFirst = false,
    this.noCut = false,
    this.noFasting = false,
    this.noAutoPicks = false,
    this.generalProtein = false,
    this.generalWater = false,
  });

  final String id;
  final NeedGroup group;
  final String? parent;
  final Set<String> avoid;
  final Set<String> caution;
  final Set<String> prefer;
  final Set<String> contains;
  final Set<String> maybe;
  final String? diet;
  final Set<String> contained;
  final Set<String> check;
  final bool askFirst;
  final bool noCut;
  final bool noFasting;
  final bool noAutoPicks;
  final bool generalProtein;
  final bool generalWater;

  bool get isFood => group.index <= NeedGroup.diet.index;
}

const List<Need> kNeeds = [
  Need(id: 'egg', group: NeedGroup.allergy, contains: {'egg'}),
  Need(id: 'fish', group: NeedGroup.allergy, contains: {'fish'}),
  Need(id: 'milk', group: NeedGroup.allergy, contains: {'milk'}),
  Need(id: 'peanut', group: NeedGroup.allergy, contains: {'peanut'}, maybe: {'lupin'}),
  Need(id: 'sesame', group: NeedGroup.allergy, contains: {'sesame'}),
  Need(id: 'shellfish', group: NeedGroup.allergy, contains: {'crustacean', 'mollusc'}),
  Need(id: 'crustacean', group: NeedGroup.allergy, contains: {'crustacean'}),
  Need(id: 'mollusc', group: NeedGroup.allergy, contains: {'mollusc'}),
  Need(id: 'soy', group: NeedGroup.allergy, contains: {'soy'}),
  Need(id: 'treenut', group: NeedGroup.allergy, contains: {'treenut'}),
  Need(id: 'wheat', group: NeedGroup.allergy, contains: {'gluten'}),
  Need(id: 'celery', group: NeedGroup.allergy, contains: {'celery'}),
  Need(id: 'lupin', group: NeedGroup.allergy, contains: {'lupin'}),
  Need(id: 'mustard', group: NeedGroup.allergy, contains: {'mustard'}),
  Need(id: 'sulphite', group: NeedGroup.allergy, contains: {'sulphite'}),
  Need(id: 'coeliac', group: NeedGroup.intolerance, contains: {'gluten'}),
  Need(id: 'glutensens', group: NeedGroup.intolerance, contains: {'gluten'}),
  Need(id: 'lactose', group: NeedGroup.intolerance, contains: {'lactose'}),
  Need(id: 'caffeine', group: NeedGroup.intolerance, contains: {'caffeine'}),
  Need(id: 'vegetarian', group: NeedGroup.diet, contains: {'fish', 'crustacean', 'mollusc', 'pork', 'beef', 'gelatine'}, diet: 'vegetarian', contained: {'a:alaska-pollock-fish', 'a:anchovies-white', 'a:bacon', 'a:bass', 'a:beef', 'a:beef-broth-bouillon-canned-soup', 'a:beef-cheeks', 'a:beef-liver', 'a:beef-steak', 'a:beef-strips', 'a:beef-tenderloin', 'a:blood-pudding', 'a:calamari', 'a:canned-tuna-water', 'a:chicken-breast', 'a:chicken-broth', 'a:chicken-broth-cube-dry-soup', 'a:chicken-drumstick', 'a:chicken-liver', 'a:chicken-sausage', 'a:chicken-tenders', 'a:chicken-thighs', 'a:chicken-wing', 'a:chorizo', 'a:clam', 'a:cockles', 'a:cod', 'a:crab', 'a:cuttlefish-mixed-specy-mollusk', 'a:dorade', 'a:dover-sole', 'a:duck', 'a:duck-breast', 'a:european-turbot-fish', 'a:fish-broth', 'a:fish-sticks', 'a:frozen-fish-fillets', 'a:frozen-salmon-patties', 'a:frozen-shrimp', 'a:ground-beef', 'a:ground-chicken', 'a:ground-meat', 'a:ground-pork', 'a:ground-turkey', 'a:grouper-mixed-specy-fish', 'a:halibut', 'a:hot-dog', 'a:jamon-iberico', 'a:lamb', 'a:lamb-chops', 'a:lamb-leg', 'a:lamb-shoulder', 'a:langoustine', 'a:lobster', 'a:lonza', 'a:mackerel', 'a:mixed-specy-whiting-fish', 'a:monkfish-fish', 'a:mortadella', 'a:mussel', 'a:octopus', 'a:oxtail', 'a:oyster', 'a:pate', 'a:picanha', 'a:pork-belly', 'a:pork-cheek', 'a:pork-chops', 'a:pork-loin', 'a:pork-ribs', 'a:pork-sausage', 'a:pork-shoulder', 'a:pork-tenderloin', 'a:preserved-anchovies', 'a:rabbit', 'a:razor-clams', 'a:red-mullet', 'a:ribeye-steak', 'a:rotisserie-chicken', 'a:salami', 'a:salmon', 'a:salt-cod', 'a:sandwich-meat', 'a:sardines-in-oil', 'a:scallop', 'a:serrano-ham', 'a:shrimp', 'a:skipjack-tuna-fish', 'a:smoked-salmon', 'a:sobrasada', 'a:surimi-fish', 'a:swordfish', 'a:tilapia', 'a:trout', 'a:tuna', 'a:tuna-in-oil', 'a:turkey-breast', 'a:veal-scallopini', 'a:whole-chicken'}),
  Need(id: 'vegan', group: NeedGroup.diet, contains: {'milk', 'egg', 'fish', 'crustacean', 'mollusc', 'pork', 'beef', 'gelatine'}, diet: 'vegan', contained: {'a:alaska-pollock-fish', 'a:anchovies-white', 'a:bacon', 'a:bass', 'a:beef', 'a:beef-broth-bouillon-canned-soup', 'a:beef-cheeks', 'a:beef-liver', 'a:beef-steak', 'a:beef-strips', 'a:beef-tenderloin', 'a:blood-pudding', 'a:calamari', 'a:canned-tuna-water', 'a:chicken-breast', 'a:chicken-broth', 'a:chicken-broth-cube-dry-soup', 'a:chicken-drumstick', 'a:chicken-liver', 'a:chicken-sausage', 'a:chicken-tenders', 'a:chicken-thighs', 'a:chicken-wing', 'a:chorizo', 'a:clam', 'a:cockles', 'a:cod', 'a:crab', 'a:cuttlefish-mixed-specy-mollusk', 'a:dorade', 'a:dover-sole', 'a:duck', 'a:duck-breast', 'a:european-turbot-fish', 'a:fish-broth', 'a:fish-sticks', 'a:frozen-fish-fillets', 'a:frozen-salmon-patties', 'a:frozen-shrimp', 'a:ground-beef', 'a:ground-chicken', 'a:ground-meat', 'a:ground-pork', 'a:ground-turkey', 'a:grouper-mixed-specy-fish', 'a:halibut', 'a:honey', 'a:hot-dog', 'a:jamon-iberico', 'a:lamb', 'a:lamb-chops', 'a:lamb-leg', 'a:lamb-shoulder', 'a:langoustine', 'a:lobster', 'a:lonza', 'a:mackerel', 'a:mixed-specy-whiting-fish', 'a:monkfish-fish', 'a:mortadella', 'a:mussel', 'a:octopus', 'a:oxtail', 'a:oyster', 'a:pate', 'a:picanha', 'a:pork-belly', 'a:pork-cheek', 'a:pork-chops', 'a:pork-loin', 'a:pork-ribs', 'a:pork-sausage', 'a:pork-shoulder', 'a:pork-tenderloin', 'a:preserved-anchovies', 'a:rabbit', 'a:razor-clams', 'a:red-mullet', 'a:ribeye-steak', 'a:rotisserie-chicken', 'a:salami', 'a:salmon', 'a:salt-cod', 'a:sandwich-meat', 'a:sardines-in-oil', 'a:scallop', 'a:serrano-ham', 'a:shrimp', 'a:skipjack-tuna-fish', 'a:smoked-salmon', 'a:sobrasada', 'a:surimi-fish', 'a:swordfish', 'a:tilapia', 'a:trout', 'a:tuna', 'a:tuna-in-oil', 'a:turkey-breast', 'a:veal-scallopini', 'a:whole-chicken'}),
  Need(id: 'pescatarian', group: NeedGroup.diet, contains: {'pork', 'beef', 'gelatine'}, contained: {'a:bacon', 'a:beef', 'a:beef-cheeks', 'a:beef-liver', 'a:beef-steak', 'a:beef-strips', 'a:beef-tenderloin', 'a:blood-pudding', 'a:chicken-breast', 'a:chicken-broth', 'a:chicken-broth-cube-dry-soup', 'a:chicken-drumstick', 'a:chicken-liver', 'a:chicken-sausage', 'a:chicken-tenders', 'a:chicken-thighs', 'a:chicken-wing', 'a:chorizo', 'a:duck', 'a:duck-breast', 'a:ground-beef', 'a:ground-chicken', 'a:ground-meat', 'a:ground-pork', 'a:ground-turkey', 'a:hot-dog', 'a:jamon-iberico', 'a:lamb', 'a:lamb-chops', 'a:lamb-leg', 'a:lamb-shoulder', 'a:lonza', 'a:mortadella', 'a:oxtail', 'a:pate', 'a:picanha', 'a:pork-belly', 'a:pork-cheek', 'a:pork-chops', 'a:pork-loin', 'a:pork-ribs', 'a:pork-sausage', 'a:pork-shoulder', 'a:pork-tenderloin', 'a:rabbit', 'a:ribeye-steak', 'a:rotisserie-chicken', 'a:salami', 'a:sandwich-meat', 'a:serrano-ham', 'a:sobrasada', 'a:turkey-breast', 'a:veal-scallopini', 'a:whole-chicken'}),
  Need(id: 'halal', group: NeedGroup.diet, contains: {'pork', 'alcohol', 'gelatine'}, maybe: {'crustacean', 'mollusc'}, contained: {'a:blood-pudding'}, check: {'a:bacon', 'a:beef', 'a:beef-broth-bouillon-canned-soup', 'a:beef-cheeks', 'a:beef-liver', 'a:beef-steak', 'a:beef-strips', 'a:beef-tenderloin', 'a:chicken-breast', 'a:chicken-broth', 'a:chicken-broth-cube-dry-soup', 'a:chicken-drumstick', 'a:chicken-liver', 'a:chicken-sausage', 'a:chicken-tenders', 'a:chicken-thighs', 'a:chicken-wing', 'a:chorizo', 'a:duck', 'a:duck-breast', 'a:ground-beef', 'a:ground-chicken', 'a:ground-meat', 'a:ground-pork', 'a:ground-turkey', 'a:hot-dog', 'a:jamon-iberico', 'a:lamb', 'a:lamb-chops', 'a:lamb-leg', 'a:lamb-shoulder', 'a:lonza', 'a:mortadella', 'a:oxtail', 'a:pate', 'a:picanha', 'a:pork-belly', 'a:pork-cheek', 'a:pork-chops', 'a:pork-loin', 'a:pork-ribs', 'a:pork-sausage', 'a:pork-shoulder', 'a:pork-tenderloin', 'a:rabbit', 'a:ribeye-steak', 'a:rotisserie-chicken', 'a:salami', 'a:sandwich-meat', 'a:serrano-ham', 'a:sobrasada', 'a:turkey-breast', 'a:veal-scallopini', 'a:whole-chicken'}),
  Need(id: 'kosher', group: NeedGroup.diet, contains: {'pork', 'crustacean', 'mollusc', 'gelatine'}, contained: {'a:blood-pudding', 'a:monkfish-fish', 'a:rabbit'}, check: {'a:american-cheese', 'a:bacon', 'a:balsamic-glaze', 'a:balsamic-vinegar', 'a:beef', 'a:beef-broth-bouillon-canned-soup', 'a:beef-cheeks', 'a:beef-liver', 'a:beef-steak', 'a:beef-strips', 'a:beef-tenderloin', 'a:blue-cheese', 'a:brandy', 'a:brie', 'a:burrata', 'a:caesar-dressing', 'a:camembert', 'a:cheddar-cheese', 'a:cheese-sauce', 'a:chicken-breast', 'a:chicken-broth', 'a:chicken-broth-cube-dry-soup', 'a:chicken-drumstick', 'a:chicken-liver', 'a:chicken-sausage', 'a:chicken-tenders', 'a:chicken-thighs', 'a:chicken-wing', 'a:chorizo', 'a:cottage-cheese', 'a:cream-cheese', 'a:duck', 'a:duck-breast', 'a:edam-cheese', 'a:european-turbot-fish', 'a:feta', 'a:goat-cheese', 'a:gorgonzola', 'a:gouda-cheese', 'a:grated-parmesan-cheese', 'a:ground-beef', 'a:ground-chicken', 'a:ground-meat', 'a:ground-pork', 'a:ground-turkey', 'a:gruyere-cheese', 'a:halloumi', 'a:hot-dog', 'a:jamon-iberico', 'a:lamb', 'a:lamb-chops', 'a:lamb-leg', 'a:lamb-shoulder', 'a:lonza', 'a:manchego', 'a:mascarpone', 'a:mortadella', 'a:mozzarella-cheese', 'a:oxtail', 'a:parmesan-cheese', 'a:pate', 'a:pecorino-romano', 'a:pesto-refrigerated-sauce', 'a:picanha', 'a:pork-belly', 'a:pork-cheek', 'a:pork-chops', 'a:pork-loin', 'a:pork-ribs', 'a:pork-sausage', 'a:pork-shoulder', 'a:pork-tenderloin', 'a:provolone-cheese', 'a:quark', 'a:queso-fresco-cheese', 'a:red-wine', 'a:red-wine-vinegar', 'a:ribeye-steak', 'a:ricotta', 'a:rose-wine', 'a:rotisserie-chicken', 'a:salami', 'a:sandwich-meat', 'a:serrano-ham', 'a:sherry-vinegar', 'a:skyr', 'a:sobrasada', 'a:surimi-fish', 'a:swiss-cheese', 'a:swordfish', 'a:thin-sliced-cheese', 'a:turkey-breast', 'a:veal-scallopini', 'a:vermouth', 'a:white-wine', 'a:white-wine-vinegar', 'a:whole-chicken'}),
  Need(id: 'nobeef', group: NeedGroup.diet, contains: {'beef'}, check: {'a:frozen-yogurt', 'a:jelly', 'a:pate', 'a:plain-skim-milk-yogurt', 'a:sour-cream', 'a:yogurt'}),
  Need(id: 'noalcohol', group: NeedGroup.diet, contains: {'alcohol'}),
  Need(id: 'shoulder', group: NeedGroup.joints, avoid: {'shoulderend'}, caution: {'overhead', 'hanging', 'inverted'}, prefer: {'supported'}),
  Need(id: 'wrist', group: NeedGroup.joints, avoid: {'wrist'}, caution: {'grip'}, prefer: {'supported'}),
  Need(id: 'lowback', group: NeedGroup.joints, caution: {'hinge', 'axial', 'flexion', 'twist'}, prefer: {'supported'}),
  Need(id: 'hip', group: NeedGroup.joints, caution: {'deepknee', 'impact', 'balance'}, prefer: {'supported'}),
  Need(id: 'knee', group: NeedGroup.joints, caution: {'deepknee', 'impact', 'kneeling'}, prefer: {'supported'}),
  Need(id: 'arthritis', group: NeedGroup.joints, caution: {'wrist', 'grip', 'impact'}, prefer: {'supported'}),
  Need(id: 'hypermobile', group: NeedGroup.joints, avoid: {'shoulderend'}, caution: {'hanging', 'overhead', 'inverted', 'balance', 'impact'}, prefer: {'supported'}),
  Need(id: 'bone', group: NeedGroup.joints, avoid: {'flexion'}, caution: {'twist', 'impact', 'balance', 'hinge'}, prefer: {'standing'}),
  Need(id: 'spinefracture', group: NeedGroup.joints, avoid: {'impact', 'twist', 'flexion'}, parent: 'bone'),
  Need(id: 'asthma', group: NeedGroup.health),
  Need(id: 'bloodpressure', group: NeedGroup.health, caution: {'brace', 'axial', 'inverted'}, prefer: {'supported'}),
  Need(id: 'diabetes', group: NeedGroup.health, caution: {'brace', 'inverted', 'impact'}, noFasting: true),
  Need(id: 'heart', group: NeedGroup.health, avoid: {'brace', 'inverted', 'impact', 'vigorous'}, caution: {'axial'}, prefer: {'supported', 'seated'}, askFirst: true, generalWater: true),
  Need(id: 'kidney', group: NeedGroup.health, askFirst: true, noCut: true, generalProtein: true, generalWater: true),
  Need(id: 'fatigue', group: NeedGroup.health, avoid: {'impact', 'brace', 'axial', 'hinge', 'hanging', 'inverted', 'vigorous'}, caution: {'standing', 'overhead', 'floor', 'deepknee', 'balance'}, prefer: {'supine', 'seated', 'supported'}, askFirst: true, noAutoPicks: true),
  Need(id: 'wheelchair', group: NeedGroup.moving, avoid: {'standing', 'legs', 'kneeling', 'inverted', 'floor', 'shoulderend'}, caution: {'overhead', 'hanging', 'wrist', 'balance'}, prefer: {'seated', 'supported', 'chairok'}),
  Need(id: 'wheelchairlegs', group: NeedGroup.moving, parent: 'wheelchair'),
  Need(id: 'balance', group: NeedGroup.moving, avoid: {'balance', 'inverted'}, caution: {'axial', 'impact', 'floor', 'hinge'}, prefer: {'supported'}),
  Need(id: 'neuro', group: NeedGroup.moving, avoid: {'balance', 'inverted', 'brace'}, caution: {'impact', 'floor', 'overhead', 'axial', 'grip'}, prefer: {'supported', 'seated'}, askFirst: true),
  Need(id: 'lowvision', group: NeedGroup.moving, caution: {'inverted'}),
  Need(id: 'periods', group: NeedGroup.cycle),
  Need(id: 'missedperiods', group: NeedGroup.cycle, avoid: {'impact'}, caution: {'axial'}, prefer: {'supported'}, askFirst: true, noCut: true, noFasting: true),
  Need(id: 'pregnancy', group: NeedGroup.cycle, avoid: {'supine', 'prone', 'impact', 'inverted', 'brace'}, caution: {'balance', 'axial', 'flexion', 'hanging', 'vigorous'}, prefer: {'supported', 'seated'}, contains: {'alcohol'}, maybe: {'caffeine'}, check: {'a:pate', 'a:beef-liver', 'a:chicken-liver', 'a:swordfish', 'a:brie', 'a:camembert', 'a:blue-cheese', 'a:gorgonzola', 'a:smoked-salmon', 'a:oyster'}, askFirst: true, noCut: true, noFasting: true),
  Need(id: 'postpartum', group: NeedGroup.cycle, avoid: {'impact', 'flexion', 'brace'}, caution: {'axial', 'hinge', 'twist'}, prefer: {'supported', 'seated'}, askFirst: true, noCut: true, noFasting: true),
  Need(id: 'pelvicfloor', group: NeedGroup.cycle, avoid: {'impact'}, caution: {'brace', 'axial', 'hinge', 'flexion'}, prefer: {'supported', 'seated'}),
  Need(id: 'menopause', group: NeedGroup.cycle, caution: {'impact'}, prefer: {'standing', 'balance'}),
  Need(id: 'anxiety', group: NeedGroup.mind, caution: {'brace'}, prefer: {'supported'}),
  Need(id: 'lowmood', group: NeedGroup.mind, prefer: {'supported'}),
  Need(id: 'stress', group: NeedGroup.mind, prefer: {'supported'}),
  Need(id: 'adhd', group: NeedGroup.mind),
  Need(id: 'eating', group: NeedGroup.mind, avoid: {'impact'}, prefer: {'supported'}, askFirst: true, noCut: true, noFasting: true),
];

final Map<String, Need> kNeedById = {for (final n in kNeeds) n.id: n};
