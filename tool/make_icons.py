"""أيقونات التطبيق من شعار النخلة، بالإحداثيات نفسها في palm_mark.dart."""
import re, cairocffi as cairo

src = open('lib/widgets/palm_mark.dart', encoding='utf8').read()
def table(name):
    body = src.split(f'{name} = [')[1].split('];')[0]
    return [[float(v) for v in re.findall(r'[\d.]+', row)] for row in re.findall(r'\[([^\]]+)\]', body)]
TALL, SHORT = table('_tall'), table('_short')

def draw(path, size, share, radius):
    """[share] حصة الرسم من عرض الأيقونة، و[radius] استدارة الزوايا."""
    s = cairo.ImageSurface(cairo.FORMAT_ARGB32, size, size); c = cairo.Context(s)
    r = radius * size
    c.new_sub_path()
    for x, y, a in ((size-r, r, -90), (size-r, size-r, 0), (r, size-r, 90), (r, r, 180)):
        c.arc(x, y, r, a*3.14159265/180, (a+90)*3.14159265/180)
    c.close_path(); c.clip()
    rgb = lambda h: c.set_source_rgb(*(int(h[i:i+2], 16)/255 for i in (0, 2, 4)))
    rgb('0D4C3B'); c.paint()
    k = size * share / 536
    c.translate((size - 536*k)/2, size/2 - 215*k); c.scale(k, k)
    rgb('16614D'); c.move_to(-900, 404); c.line_to(0, 404); c.curve_to(133, 378, 312, 367, 536, 372)
    c.line_to(1500, 372); c.line_to(1500, 2000); c.line_to(-900, 2000); c.close_path(); c.fill()
    rgb('F3B335'); c.arc(259, 213, 129, 0, 7); c.fill()
    rgb('06392A'); c.set_line_cap(cairo.LINE_CAP_ROUND)
    for fronds, w, trunk in ((TALL, 20, [(190,145),(214,145),(186,440),(160,440)]), (SHORT, 13.5, [(404,284),(424,284),(410,440),(391,440)])):
        c.set_line_width(w)
        for x0, y0, qx, qy, x1, y1 in fronds:
            c.move_to(x0, y0)
            c.curve_to(x0+2/3*(qx-x0), y0+2/3*(qy-y0), x1+2/3*(qx-x1), y1+2/3*(qy-y1), x1, y1); c.stroke()
        c.move_to(*trunk[0]); [c.line_to(*p) for p in trunk[1:]]; c.close_path(); c.fill()
    s.write_to_png(path)

for n in (192, 512):
    draw(f'web/icons/Icon-{n}.png', n, 0.86, 0.2)
    draw(f'web/icons/Icon-maskable-{n}.png', n, 0.66, 0)
draw('web/favicon.png', 48, 0.94, 0.2)
for name, n in (('mdpi',48),('hdpi',72),('xhdpi',96),('xxhdpi',144),('xxxhdpi',192)):
    draw(f'android/app/src/main/res/mipmap-{name}/ic_launcher.png', n, 0.86, 0.2)
