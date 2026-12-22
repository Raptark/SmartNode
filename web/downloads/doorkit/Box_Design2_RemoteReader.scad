// DoorKit Box - التصميم 2: البوكس الكبير جوه من غير قارئ + علبة صغيرة للقارئ عند الباب (كابل نت لحد متر)
// افتحه في OpenSCAD (مجاني) -> F6 -> File > Export > STL
// غيّر part = "base" أو "lid" أو "both" (للعرض بس)
// قيس الموديولات بتاعتك وعدّل المقاسات تحت لو مختلفة.

part = "both";   // "base" = قاعدة البوكس الكبير | "lid" = غطاه | "reader" = علبة القارئ | "reader_lid" = غطا علبة القارئ | "both" = عرض الكل
with_reader = false;     // البوكس الكبير غطاه سادة (القارئ في علبة لوحده)

// ---------- المقاسات الداخلية ----------
in_x = 150;  in_y = 100;  in_z = 45;
wall = 2.6;  floor_t = 2.6;  lid_t = 2.4;
corner_r = 6;
lid_lip = 3;           // الحافة اللي بتدخل جوه البوكس
tol = 0.35;            // سماحية

// ---------- الموديولات (x, y = مكان الركن داخل البوكس) ----------
// [اسم, x, y, طول, عرض]
psu   = ["PSU 5V (HLK-5M05)", 6, 16, 38, 23];
mcu   = ["NodeMCU v3",        52, 16, 58, 31];
relay = ["Relay 1CH",         52, 56, 50, 26];   // ريلاي قناة واحدة (قيسه)
buck  = ["Wago x2",            6, 48, 38, 22];  // مكان وصلتين Wago (5V و GND)
frame_h = 4;  frame_w = 1.6;

// RC522 تحت الغطا
rfid_w = 60; rfid_h = 40;

// فتحات الكابلات (PG7 = 12.5 مم)
gland_d = 12.6;
glands_x = [35, 75, 115];   // 3 فتحات: 220V / سلكين زرار الفتح / كابل النت للقارئ

// زرار الريسيت: جوه البوكس افتراضياً (أمان). true = يعمل فتحة دبوس 2.5 مم في الجنب
reset_pinhole = false;

$fn = 48;
out_x = in_x + 2*wall; out_y = in_y + 2*wall; out_z = in_z + floor_t;

module rbox(x, y, z, r) {
  hull() for (i=[r, x-r]) for (j=[r, y-r]) translate([i, j, 0]) cylinder(r=r, h=z);
}

module frame(m) {   // مجرى بيمسك الموديول (يتثبت بسيليكون/لزق تقيل كمان)
  translate([wall + m[1] - frame_w - tol, wall + m[2] - frame_w - tol, floor_t])
  difference() {
    cube([m[3] + 2*(frame_w+tol), m[4] + 2*(frame_w+tol), frame_h]);
    translate([frame_w, frame_w, -1]) cube([m[3] + 2*tol, m[4] + 2*tol, frame_h + 2]);
    // فتحات في الركن عشان الموديول يطلع بسهولة
    translate([-1, (m[4])/2 - 4, 1.5]) cube([m[3]+10, 8+2*frame_w, frame_h]);
  }
}

post_d = 8; post_hole = 2.6;   // مسمار M3 قلاووظ ذاتي (أو heat-insert)
posts = [[wall+post_d/2, wall+post_d/2], [out_x-wall-post_d/2, wall+post_d/2],
         [wall+post_d/2, out_y-wall-post_d/2], [out_x-wall-post_d/2, out_y-wall-post_d/2]];

module base() {
  difference() {
    union() {
      difference() {
        rbox(out_x, out_y, out_z, corner_r);
        translate([wall, wall, floor_t]) rbox(in_x, in_y, in_z + 1, corner_r - wall);
      }
      for (p = posts) translate([p[0], p[1], 0]) cylinder(d=post_d, h=out_z - lid_lip - 0.5);
      frame(psu); frame(mcu); frame(relay); frame(buck);
    }
    // خرم مسامير الغطا
    for (p = posts) translate([p[0], p[1], floor_t]) cylinder(d=post_hole, h=out_z);
    // فتحات الكابلات في الجنب اللي تحت (يتركب البوكس والفتحات لتحت عشان المطر)
    for (gx = glands_x) translate([gx, -1, floor_t + 14]) rotate([-90, 0, 0]) cylinder(d=gland_d, h=wall + 2);
    // فتحات صوت البازر في الجنب الشمال
    for (i=[0:3]) for (j=[0:2]) translate([-1, 76 + i*5, floor_t + 10 + j*5]) rotate([0, 90, 0]) cylinder(d=2.2, h=wall + 2);
    // تهوية جنب الباور سبلاي (الجنب الشمال)
    for (i=[0:4]) translate([-1, 20 + i*5, floor_t + 8]) cube([wall + 2, 2.4, 16]);
    // تعليق على الحيطة: 4 خروم بخابور 6 مم + مسمار 4 مم (راس غاطسة)
    for (x=[22, out_x - 22]) for (y=[out_y/2 - 30, out_y/2 + 30]) translate([x, y, -1]) {
      cylinder(d=4.5, h=floor_t + 2);
      translate([0, 0, floor_t + 1 - 2.2]) cylinder(d1=4.5, d2=8.6, h=2.21);
    }
    if (reset_pinhole) translate([out_x - wall - 1, out_y - 20, floor_t + 20]) rotate([0, 90, 0]) cylinder(d=2.5, h=wall + 2);
  }
}

module lid() {
  difference() {
    union() {
      rbox(out_x, out_y, lid_t, corner_r);
      // الحافة الداخلية (بتقفل على البوكس من جوه)
      translate([wall + tol, wall + tol, lid_t]) difference() {
        rbox(in_x - 2*tol, in_y - 2*tol, lid_lip, corner_r - wall);
        translate([1.6, 1.6, -1]) rbox(in_x - 2*tol - 3.2, in_y - 2*tol - 3.2, lid_lip + 2, corner_r - wall - 1);
      }
      // إطار الـ RC522 تحت الغطا (في نص الغطا)
      if (with_reader) translate([out_x/2 - rfid_w/2 - 1.6 - tol, out_y/2 - rfid_h/2 - 1.6 - tol, lid_t]) difference() {
        cube([rfid_w + 3.2 + 2*tol, rfid_h + 3.2 + 2*tol, 3.5]);
        translate([1.6, 1.6, -1]) cube([rfid_w + 2*tol, rfid_h + 2*tol, 6]);
        translate([-1, 6, 1.5]) cube([4, rfid_h - 8, 5]);   // مخرج سلك الهيدر
      }
    }
    // خروم مسامير الغطا (M3 راس غاطسة)
    for (p = posts) translate([p[0], p[1], -1]) {
      cylinder(d=3.4, h=lid_t + lid_lip + 2);
      cylinder(d1=6.4, d2=3.4, h=1.6 + 1);
    }
    // فك الحافة عند المسامير
    for (p = posts) translate([p[0], p[1], lid_t - 0.01]) cylinder(d=post_d + 1.2, h=lid_lip + 1);
    // تخفيف سُمك الغطا فوق القارئ لـ 1.4 مم = قراءة أحسن
    if (with_reader) translate([out_x/2 - rfid_w/2 + 4, out_y/2 - rfid_h/2 + 3, 1.4]) cube([rfid_w - 8, rfid_h - 6, lid_t]);
    // علامة الكارت محفورة من فوق
    if (with_reader) translate([out_x/2, out_y/2, -0.01]) mirror([1, 0, 0]) card_mark();
  }
}

module card_mark() {   // 3 موجات + كارت = "قرّب الكارت هنا"
  linear_extrude(0.6) {
    difference() { translate([-14, -9]) square([22, 18], center=false); translate([-12.6, -7.6]) square([19.2, 15.2]); }
    for (r = [6, 10, 14]) translate([12, 0]) intersection() {
      difference() { circle(r=r); circle(r=r - 1.4); }
      polygon([[0,0], [30, -18], [30, 18]]);
    }
  }
}

// ---------- علبة القارئ الصغيرة (الطريقة 2: القارئ عند الباب بكابل نت) ----------
r_in_x = 66; r_in_y = 46; r_in_z = 16;    // RC522 (60×40) + هيدر + سلوك
r_wall = 2.2; r_floor = 2.2; r_lid = 2.0;
r_out_x = r_in_x + 2*r_wall; r_out_y = r_in_y + 2*r_wall; r_out_z = r_in_z + r_floor;
cable_d = 7;   // فتحة كابل النت (ممكن تكبّرها لـ 12.6 لو هتحط جلاند PG7)

module reader_box() {
  difference() {
    union() {
      difference() {
        rbox(r_out_x, r_out_y, r_out_z, 4);
        translate([r_wall, r_wall, r_floor]) rbox(r_in_x, r_in_y, r_in_z + 1, 2);
      }
      for (x = [r_wall + 3.5, r_out_x - r_wall - 3.5]) for (y = [r_wall + 3.5, r_out_y - r_wall - 3.5])
        translate([x, y, 0]) cylinder(d = 6, h = r_out_z - 2.5);
    }
    for (x = [r_wall + 3.5, r_out_x - r_wall - 3.5]) for (y = [r_wall + 3.5, r_out_y - r_wall - 3.5])
      translate([x, y, r_floor]) cylinder(d = 2.4, h = r_out_z);
    // كابل النت من تحت
    translate([r_out_x / 2, -1, r_floor + 6]) rotate([-90, 0, 0]) cylinder(d = cable_d, h = r_wall + 2);
    // خرمين تعليق على الحيطة
    for (x = [r_out_x / 2 - 18, r_out_x / 2 + 18]) translate([x, r_out_y / 2, -1]) {
      cylinder(d = 4.2, h = r_floor + 2);
      translate([0, 0, r_floor + 1 - 2]) cylinder(d1 = 4.2, d2 = 8, h = 2.01);
    }
  }
}
module reader_lid() {
  difference() {
    union() {
      rbox(r_out_x, r_out_y, r_lid, 4);
      translate([r_wall + tol, r_wall + tol, r_lid]) difference() {
        rbox(r_in_x - 2*tol, r_in_y - 2*tol, 2.5, 2);
        translate([1.4, 1.4, -1]) rbox(r_in_x - 2*tol - 2.8, r_in_y - 2*tol - 2.8, 5, 1.5);
      }
    }
    for (x = [r_wall + 3.5, r_out_x - r_wall - 3.5]) for (y = [r_wall + 3.5, r_out_y - r_wall - 3.5]) translate([x, y, -1]) {
      cylinder(d = 3.2, h = 10); cylinder(d1 = 6, d2 = 3.2, h = 2.4);
    }
    for (p = [[r_wall + 3.5, r_wall + 3.5], [r_out_x - r_wall - 3.5, r_wall + 3.5], [r_wall + 3.5, r_out_y - r_wall - 3.5], [r_out_x - r_wall - 3.5, r_out_y - r_wall - 3.5]])
      translate([p[0], p[1], r_lid - 0.01]) cylinder(d = 7.2, h = 3);
    // سُمك رفيع فوق الهوائي + علامة الكارت
    translate([r_out_x / 2 - 22, r_out_y / 2 - 15, 1.2]) cube([44, 30, 3]);
    translate([r_out_x / 2, r_out_y / 2, -0.01]) mirror([1, 0, 0]) scale(0.8) card_mark();
  }
}

if (part == "base") base();
else if (part == "lid") lid();
else if (part == "reader") reader_box();
else if (part == "reader_lid") reader_lid();
else { base(); translate([0, out_y + 15, 0]) lid(); translate([out_x + 15, 0, 0]) { reader_box(); translate([0, r_out_y + 15, 0]) reader_lid(); } }
