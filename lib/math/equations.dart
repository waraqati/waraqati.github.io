import '../models/subject.dart';
import 'math_parser.dart';

/// المواد التي يظهر فيها زر المعادلات مباشرة. البقية تجده في «المزيد».
extension SubjectMath on Subject {
  bool get usesMath => switch (this) {
    Subject.physics ||
    Subject.math ||
    Subject.chemistry ||
    Subject.computer ||
    Subject.science => true,
    _ => false,
  };
}

/// المواد التي يظهر فيها زر الآيات مباشرة. البقية تجده في «المزيد».
extension SubjectQuran on Subject {
  bool get usesQuran => this == Subject.islamic || this == Subject.arabic;
}

/// مواضع المعادلات في النص (والآيات، فهي كتل مثلها)، مع علامتي الفتح والإغلاق.
List<(int start, int end, String source)> equationsIn(String text) => [
  if (text.contains(equationOpen))
    for (final m in equationPattern.allMatches(text)) (m.start, m.end, m[1]!),
];

String wrapEquation(String source) =>
    '$equationOpen${source.replaceAll(equationOpen, '').replaceAll(equationClose, '').replaceAll('\n', ' ').trim()}$equationClose';

/// رمز أو قالب في لوحة المعادلات. الأقواس الفارغة `{}` خانات تُملأ بالترتيب.
class MathKey {
  const MathKey(this.insert, {this.show, this.name});

  final String insert;

  /// ما يُعرض على الزر إن اختلف عن المُدرج.
  final String? show;
  final String? name;
}

class MathPalette {
  const MathPalette(this.title, this.keys, {this.wide = false});

  final String title;
  final List<MathKey> keys;

  /// القوانين الجاهزة تحتاج أزراراً عريضة باسم.
  final bool wide;
}

List<MathKey> _keys(String symbols) => [
  for (final s in symbols.split(' ')) MathKey(s),
];

final MathPalette _basic = MathPalette('أساسي', [
  const MathKey('{|}', show: '{a|b}', name: 'كسر'),
  const MathKey('^{}', show: 'x^{2}', name: 'أس'),
  const MathKey('_{}', show: 'x_{1}', name: 'دليل سفلي'),
  const MathKey('_{}^{}', show: 'x_{1}^{2}', name: 'دليل وأس'),
  const MathKey('√{}', show: '√{x}', name: 'جذر تربيعي'),
  const MathKey('∛{}', show: '∛{x}', name: 'جذر تكعيبي'),
  const MathKey('root{|}', show: 'root{n|x}', name: 'جذر نوني'),
  const MathKey('()', show: '(x)', name: 'قوسان'),
  const MathKey('[]', show: '[x]', name: 'قوسان مربعان'),
  const MathKey('abs{}', show: 'abs{x}', name: 'قيمة مطلقة'),
  ..._keys('+ − × ÷ = ≠ ± ∓ < > ≤ ≥ ≈ ∝ ∞ % · / ! :'),
]);

final MathPalette _greek = MathPalette(
  'يونانية',
  _keys('α β γ δ ε ζ η θ λ μ ν ξ π ρ σ τ φ χ ψ ω Γ Δ Θ Λ Π Σ Φ Ψ Ω'),
);

final MathPalette _geometry = MathPalette('هندسة ومتجهات', [
  const MathKey('vec{}', show: 'vec{F}', name: 'متجه'),
  const MathKey('bar{}', show: 'bar{AB}', name: 'خط فوق'),
  const MathKey('hat{}', show: 'hat{x}', name: 'قبعة'),
  const MathKey('∠{}', show: '∠A', name: 'زاوية'),
  const MathKey('^{∘}', show: '90°', name: 'درجة'),
  ..._keys('∠ △ □ ⊥ ∥ ≅ ∼ ≡ ′ ″ ° → ↔ ↑ ↓'),
]);

final MathPalette _functions = MathPalette('دوال ونهايات', [
  const MathKey('lim_{x→}', show: 'lim_{x→a}', name: 'نهاية'),
  const MathKey('∑_{}^{}', show: '∑_{i=1}^{n}', name: 'مجموع'),
  const MathKey('∏_{}^{}', show: '∏_{i=1}^{n}', name: 'جداء'),
  const MathKey('∫{} dx', show: '∫ f dx', name: 'تكامل'),
  const MathKey('∫_{}^{}{} dx', show: '∫_{a}^{b}', name: 'تكامل محدد'),
  const MathKey('{dy|dx}', show: '{dy|dx}', name: 'مشتقة'),
  const MathKey('{∂{}|∂{}}', show: '{∂f|∂x}', name: 'مشتقة جزئية'),
  const MathKey('f(x)', name: 'دالة'),
  const MathKey('f′(x)', name: 'مشتقة الدالة'),
  const MathKey('sin{}', show: 'sin x'),
  const MathKey('cos{}', show: 'cos x'),
  const MathKey('tan{}', show: 'tan x'),
  const MathKey('cot{}', show: 'cot x'),
  const MathKey('sec{}', show: 'sec x'),
  const MathKey('csc{}', show: 'csc x'),
  const MathKey('sin^{−1}{}', show: 'sin^{−1}', name: 'معكوس الجيب'),
  const MathKey('log{}', show: 'log x'),
  const MathKey('log_{}{}', show: 'log_{a}x', name: 'لوغاريتم بأساس'),
  const MathKey('ln{}', show: 'ln x'),
  const MathKey('e^{}', show: 'e^{x}'),
]);

final MathPalette _sets = MathPalette(
  'مجموعات ومنطق',
  _keys('∈ ∉ ⊂ ⊆ ⊃ ⊇ ∪ ∩ ∅ ∀ ∃ ∴ ∵ ∧ ∨ ¬ ⊕ ⇒ ⇔ ℕ ℤ ℚ ℝ'),
);

const MathPalette _tables = MathPalette('مصفوفات', [
  MathKey('mat{,;,}', show: 'mat{a,b;c,d}', name: 'مصفوفة 2×2'),
  MathKey('mat{,,;,,;,,}', show: 'mat{1,0,0;0,1,0;0,0,1}', name: 'مصفوفة 3×3'),
  MathKey('mat{;}', show: 'mat{x;y}', name: 'متجه عمودي'),
  MathKey('det{,;,}', show: 'det{a,b;c,d}', name: 'محدد 2×2'),
  MathKey('det{,,;,,;,,}', show: 'det{a,b,c;d,e,f;g,h,i}', name: 'محدد 3×3'),
  MathKey('sys{;}', show: 'sys{x+y=1;x−y=2}', name: 'نظام معادلات'),
  MathKey('sys{;;}', show: 'sys{a;b;c}', name: 'نظام من ثلاث'),
]);

final MathPalette _logic = MathPalette('حاسوب ومنطق', [
  ..._keys('AND OR NOT XOR NAND NOR'),
  const MathKey('bar{}', show: 'bar{A}', name: 'نفي'),
  const MathKey('()_{2}', show: '(101)_{2}', name: 'ثنائي'),
  const MathKey('()_{8}', show: '(17)_{8}', name: 'ثماني'),
  const MathKey('()_{10}', show: '(25)_{10}', name: 'عشري'),
  const MathKey('()_{16}', show: '(2F)_{16}', name: 'سداسي عشري'),
  const MathKey('2^{}', show: '2^{n}'),
  const MathKey('mod'),
  ..._keys('∧ ∨ ¬ ⊕ · + = ≠ ≤ ≥ ← →'),
]);

final MathPalette _chemistry = MathPalette('رموز كيميائية', [
  const MathKey('→', name: 'سهم التفاعل'),
  const MathKey('⇌', name: 'تفاعل انعكاسي'),
  const MathKey('→^{}', show: 'c:→^{Δ}', name: 'سهم بشرط'),
  const MathKey('⇌^{}_{}', show: 'c:⇌^{Fe}_{Δ}', name: 'انعكاسي بشرط'),
  const MathKey('^+', show: 'c:Na^+', name: 'شحنة موجبة'),
  const MathKey('^-', show: 'c:Cl^-', name: 'شحنة سالبة'),
  const MathKey('^2+', show: 'c:Ca^2+'),
  const MathKey('^2-', show: 'c:SO4^2-'),
  ..._keys('↑ ↓ + Δ'),
  const MathKey('(s)'),
  const MathKey('(l)'),
  const MathKey('(g)'),
  const MathKey('(aq)'),
  const MathKey('H2O', show: 'c:H2O'),
  const MathKey('CO2', show: 'c:CO2'),
  const MathKey('O2', show: 'c:O2'),
  const MathKey('H2SO4', show: 'c:H2SO4'),
  const MathKey('HCl', show: 'c:HCl'),
  const MathKey('NaOH', show: 'c:NaOH'),
  const MathKey('NH3', show: 'c:NH3'),
  const MathKey('Ca(OH)2', show: 'c:Ca(OH)2'),
]);

const MathPalette _physicsLaws = MathPalette('قوانين الفيزياء', wide: true, [
  MathKey('v = {d|t}', name: 'السرعة'),
  MathKey('a = {v_{2} − v_{1}|t}', name: 'التعجيل'),
  MathKey('v_{f} = v_{i} + at', name: 'الحركة 1'),
  MathKey('d = v_{i}t + {1|2}at^{2}', name: 'الحركة 2'),
  MathKey('v_{f}^{2} = v_{i}^{2} + 2ad', name: 'الحركة 3'),
  MathKey('∑vec{F} = mvec{a}', name: 'قانون نيوتن الثاني'),
  MathKey('w = mg', name: 'الوزن'),
  MathKey('F = G{m_{1}m_{2}|r^{2}}', name: 'الجذب العام'),
  MathKey('W = Fd cos θ', name: 'الشغل'),
  MathKey('KE = {1|2}mv^{2}', name: 'الطاقة الحركية'),
  MathKey('PE = mgh', name: 'الطاقة الكامنة'),
  MathKey('P = {W|t}', name: 'القدرة'),
  MathKey('vec{p} = mvec{v}', name: 'الزخم'),
  MathKey('P = {F|A}', name: 'الضغط'),
  MathKey('ρ = {m|V}', name: 'الكثافة'),
  MathKey('F = k{q_{1}q_{2}|r^{2}}', name: 'قانون كولوم'),
  MathKey('I = {V|R}', name: 'قانون أوم'),
  MathKey('P = IV = I^{2}R', name: 'القدرة الكهربائية'),
  MathKey('{1|R_{eq}} = {1|R_{1}} + {1|R_{2}}', name: 'التوازي'),
  MathKey('C = {Q|V}', name: 'السعة'),
  MathKey('ε = −N{ΔΦ|Δt}', name: 'قانون فاراداي'),
  MathKey('X_{L} = 2πfL', name: 'رادة الحث'),
  MathKey('X_{C} = {1|2πfC}', name: 'رادة السعة'),
  MathKey('Z = √{R^{2} + (X_{L} − X_{C})^{2}}', name: 'الممانعة'),
  MathKey('f_{r} = {1|2π√{LC}}', name: 'التردد الرنيني'),
  MathKey('v = λf', name: 'الموجات'),
  MathKey('{1|f} = {1|u} + {1|v}', name: 'المرايا والعدسات'),
  MathKey('E = hf', name: 'طاقة الفوتون'),
  MathKey('E = mc^{2}', name: 'تكافؤ الكتلة والطاقة'),
]);

const MathPalette _mathLaws = MathPalette('قوانين الرياضيات', wide: true, [
  MathKey('x = {−b ± √{b^{2} − 4ac}|2a}', name: 'الدستور'),
  MathKey('(a + b)^{2} = a^{2} + 2ab + b^{2}', name: 'مربع مجموع'),
  MathKey('a^{2} − b^{2} = (a − b)(a + b)', name: 'فرق مربعين'),
  MathKey('a^{3} ± b^{3} = (a ± b)(a^{2} ∓ ab + b^{2})', name: 'مكعبان'),
  MathKey('c^{2} = a^{2} + b^{2}', name: 'فيثاغورس'),
  MathKey('d = √{(x_{2} − x_{1})^{2} + (y_{2} − y_{1})^{2}}', name: 'المسافة'),
  MathKey('m = {y_{2} − y_{1}|x_{2} − x_{1}}', name: 'الميل'),
  MathKey('y − y_{1} = m(x − x_{1})', name: 'معادلة المستقيم'),
  MathKey('(x − h)^{2} + (y − k)^{2} = r^{2}', name: 'الدائرة'),
  MathKey('{x^{2}|a^{2}} + {y^{2}|b^{2}} = 1', name: 'القطع الناقص'),
  MathKey('{x^{2}|a^{2}} − {y^{2}|b^{2}} = 1', name: 'القطع الزائد'),
  MathKey('y^{2} = 4px', name: 'القطع المكافئ'),
  MathKey('sin^{2}θ + cos^{2}θ = 1', name: 'متطابقة أساسية'),
  MathKey('sin 2θ = 2 sin θ cos θ', name: 'ضعف الزاوية'),
  MathKey('{a|sin A} = {b|sin B} = {c|sin C}', name: 'قانون الجيب'),
  MathKey('a^{2} = b^{2} + c^{2} − 2bc cos A', name: 'قانون جيب التمام'),
  MathKey('A = πr^{2}', name: 'مساحة الدائرة'),
  MathKey('V = {4|3}πr^{3}', name: 'حجم الكرة'),
  MathKey('f′(x) = lim_{h→0}{f(x + h) − f(x)|h}', name: 'تعريف المشتقة'),
  MathKey('∫x^{n} dx = {x^{n+1}|n + 1} + c', name: 'تكامل القوة'),
  MathKey('∫_{a}^{b}f(x) dx = F(b) − F(a)', name: 'المبرهنة الأساسية'),
  MathKey('u_{n} = a + (n − 1)d', name: 'المتتابعة الحسابية'),
  MathKey('u_{n} = ar^{n−1}', name: 'المتتابعة الهندسية'),
  MathKey('C_{r}^{n} = {n!|r!(n − r)!}', name: 'التوافيق'),
  MathKey('P_{r}^{n} = {n!|(n − r)!}', name: 'التباديل'),
  MathKey('(cos θ + i sin θ)^{n} = cos nθ + i sin nθ', name: 'ديموافر'),
]);

const MathPalette _chemistryLaws = MathPalette('معادلات جاهزة', wide: true, [
  MathKey('2H2 + O2 -> 2H2O', show: 'c:2H2 + O2 -> 2H2O', name: 'تكوين الماء'),
  MathKey(
    'HCl + NaOH -> NaCl + H2O',
    show: 'c:HCl + NaOH -> NaCl + H2O',
    name: 'التعادل',
  ),
  MathKey(
    'N2 + 3H2 <=> 2NH3',
    show: 'c:N2 + 3H2 <=> 2NH3',
    name: 'تحضير الأمونيا',
  ),
  MathKey(
    'CaCO3 ->^{Δ} CaO + CO2↑',
    show: 'c:CaCO3 ->^{Δ} CaO + CO2↑',
    name: 'تفكك حراري',
  ),
  MathKey(
    'Zn + H2SO4 -> ZnSO4 + H2↑',
    show: 'c:Zn + H2SO4 -> ZnSO4 + H2↑',
    name: 'إحلال',
  ),
  MathKey(
    'CH4 + 2O2 -> CO2 + 2H2O',
    show: 'c:CH4 + 2O2 -> CO2 + 2H2O',
    name: 'احتراق الميثان',
  ),
  MathKey(
    'AgNO3 + NaCl -> AgCl↓ + NaNO3',
    show: 'c:AgNO3 + NaCl -> AgCl↓ + NaNO3',
    name: 'ترسيب',
  ),
]);

const MathPalette _chemistryFormulas = MathPalette(
  'قوانين حسابية',
  wide: true,
  [
    MathKey('n = {m|M}', name: 'عدد المولات'),
    MathKey('M = {n|V}', name: 'التركيز المولاري'),
    MathKey('M_{1}V_{1} = M_{2}V_{2}', name: 'التخفيف'),
    MathKey('PV = nRT', name: 'الغاز المثالي'),
    MathKey('pH = −log[H^{+}]', name: 'الأس الهيدروجيني'),
    MathKey('K_{c} = {[C]^{c}[D]^{d}|[A]^{a}[B]^{b}}', name: 'ثابت الاتزان'),
    MathKey('q = mcΔT', name: 'كمية الحرارة'),
    MathKey('ΔG = ΔH − TΔS', name: 'طاقة كبس الحرة'),
  ],
);

/// لوحات المادة، والأكثر استعمالاً فيها أولاً. كل اللوحات متاحة دائماً.
List<MathPalette> palettesFor(Subject subject, {required bool chemistry}) {
  if (chemistry) return [_chemistry, _chemistryLaws, _basic, _greek];
  final first = switch (subject) {
    Subject.physics => [_basic, _physicsLaws, _greek, _geometry, _functions],
    Subject.chemistry => [_basic, _chemistryFormulas, _greek, _functions],
    Subject.computer => [_basic, _logic, _sets, _tables, _functions],
    _ => [_basic, _mathLaws, _functions, _geometry, _sets, _tables, _greek],
  };
  const laws = [_mathLaws, _physicsLaws, _chemistryFormulas];
  return {
    ...first,
    _greek,
    _geometry,
    _functions,
    _sets,
    _tables,
    ...laws,
    _logic,
  }.toList();
}
