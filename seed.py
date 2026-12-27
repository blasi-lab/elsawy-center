import json, os, random, urllib.request, urllib.error, uuid
from datetime import date, timedelta

REF = "iuxyxgvuhxurdgpididu"
URL = f"https://{REF}.supabase.co"
SVC = open("/tmp/service.txt").read().strip()
MGMT = open("/home/sandbox/.vault/supabase-access-token-full-access-99629c/password").read().strip()

def api(path, body=None, method="POST", headers=None):
    h = {"Authorization": "Bearer " + SVC, "apikey": SVC, "Content-Type": "application/json"}
    if headers: h.update(headers)
    data = json.dumps(body).encode() if body is not None else None
    req = urllib.request.Request(URL + path, data=data, headers=h, method=method)
    try:
        r = urllib.request.urlopen(req, timeout=60)
        txt = r.read().decode()
        return json.loads(txt) if txt.strip() else None
    except urllib.error.HTTPError as e:
        raise SystemExit("HTTP %s %s -> %s" % (e.code, path, e.read().decode()[:800]))

def sql(q):
    req = urllib.request.Request(
        "https://api.supabase.com/v1/projects/%s/database/query" % REF,
        data=json.dumps({"query": q}).encode(),
        headers={"Authorization": "Bearer " + MGMT, "Content-Type": "application/json"},
        method="POST")
    try:
        return urllib.request.urlopen(req, timeout=90).read().decode()
    except urllib.error.HTTPError as e:
        raise SystemExit("SQL ERR %s: %s" % (e.code, e.read().decode()[:1500]))

def esc(s):
    return "'" + str(s).replace("'", "''") + "'"

# ---------------------------------------------------------------- demo user
EMAIL, PASS = "demo@elsawy.center", "Demo-2027"
users = api("/auth/v1/admin/users?per_page=200", method="GET") or {}
existing = [u for u in users.get("users", []) if u.get("email") == EMAIL]
if existing:
    uid = existing[0]["id"]
    api("/auth/v1/admin/users/" + uid, {"password": PASS, "email_confirm": True}, method="PUT")
else:
    u = api("/auth/v1/admin/users", {"email": EMAIL, "password": PASS, "email_confirm": True,
                                     "user_metadata": {"full_name": "تجربة — صاحب السنتر"}})
    uid = u["id"]
print("user", uid)

# ---------------------------------------------------------------- wipe old demo
sql("""
delete from center.invigilators where centre_id in (select id from center.centres where is_demo);
delete from center.committee_students where centre_id in (select id from center.centres where is_demo);
delete from center.committees where centre_id in (select id from center.centres where is_demo);
delete from center.exams where centre_id in (select id from center.centres where is_demo);
delete from center.attendance where centre_id in (select id from center.centres where is_demo);
delete from center.sessions where centre_id in (select id from center.centres where is_demo);
delete from center.enrollments where centre_id in (select id from center.centres where is_demo);
delete from center.students where centre_id in (select id from center.centres where is_demo);
delete from center.groups where centre_id in (select id from center.centres where is_demo);
delete from center.teachers where centre_id in (select id from center.centres where is_demo);
delete from center.rooms where centre_id in (select id from center.centres where is_demo);
delete from center.profiles where centre_id in (select id from center.centres where is_demo);
delete from center.centres where is_demo;
""")

cid = str(uuid.uuid4())
out = []
out.append(f"""insert into center.centres(id,name,phone,address,currency,is_demo)
values ('{cid}','سنتر النموذج — تجريبي','01000000000','القاهرة','ج.م',true);""")
out.append(f"""insert into center.profiles(id,centre_id,full_name,role) values
('{uid}','{cid}','تجربة — صاحب السنتر','owner')
on conflict (id) do update set centre_id='{cid}', role='owner', full_name='تجربة — صاحب السنتر';""")

rooms = [("قاعة ١", 30, "الدور الأول"), ("قاعة ٢", 30, "الدور الأول"),
         ("قاعة ٣", 45, "الدور التاني"), ("قاعة ٤", 45, "الدور التاني"),
         ("قاعة ٥", 60, "الدور الأرضي"), ("المسرح", 120, "الدور الأرضي")]
rid = {}
for name, cap, floor in rooms:
    i = str(uuid.uuid4()); rid[name] = i
    out.append(f"insert into center.rooms(id,centre_id,name,capacity,floor) values ('{i}','{cid}',{esc(name)},{cap},{esc(floor)});")

teachers = [("أ. محمد الصاوي", "أحياء"), ("أ. سارة عبد الله", "كيمياء"), ("أ. كريم فتحي", "فيزياء"),
            ("أ. هدى مصطفى", "رياضيات"), ("أ. عمرو شعبان", "لغة عربية")]
tid = {}
for name, subj in teachers:
    i = str(uuid.uuid4()); tid[name] = i
    out.append(f"insert into center.teachers(id,centre_id,name,subject) values ('{i}','{cid}',{esc(name)},{esc(subj)});")

# name, stage, grade, subject, teacher, room, days, start, end, capacity, price
groups = [
    ("أولى ثانوي — أحياء (أ)", "ثانوي", "أولى ثانوي", "أحياء", "أ. محمد الصاوي", "قاعة ١", [0, 3], "16:00", "18:00", 30, 400),
    ("أولى ثانوي — أحياء (ب)", "ثانوي", "أولى ثانوي", "أحياء", "أ. محمد الصاوي", "قاعة ٢", [0, 3], "18:00", "20:00", 30, 400),
    ("تانية ثانوي — أحياء", "ثانوي", "تانية ثانوي", "أحياء", "أ. محمد الصاوي", "قاعة ٣", [1, 4], "17:00", "19:00", 45, 450),
    ("تالتة ثانوي — أحياء", "ثانوي", "تالتة ثانوي", "أحياء", "أ. محمد الصاوي", "المسرح", [5], "18:00", "21:00", 120, 600),
    ("أولى ثانوي — كيمياء", "ثانوي", "أولى ثانوي", "كيمياء", "أ. سارة عبد الله", "قاعة ٤", [1, 4], "16:00", "18:00", 45, 400),
    ("تانية ثانوي — فيزياء", "ثانوي", "تانية ثانوي", "فيزياء", "أ. كريم فتحي", "قاعة ٥", [0, 3], "16:00", "18:00", 60, 450),
    ("تالتة إعدادي — رياضيات", "إعدادي", "تالتة إعدادي", "رياضيات", "أ. هدى مصطفى", "قاعة ٢", [5], "16:00", "18:00", 30, 350),
    ("تانية إعدادي — علوم", "إعدادي", "تانية إعدادي", "علوم", "أ. هدى مصطفى", "قاعة ١", [4], "15:00", "17:00", 30, 300),
    ("تالتة ثانوي — لغة عربية", "ثانوي", "تالتة ثانوي", "لغة عربية", "أ. عمرو شعبان", "قاعة ٥", [1], "19:00", "21:00", 60, 500),
]
gid = {}
for (nm, st, gr, subj, te, rm, days, s, e, cap, price) in groups:
    i = str(uuid.uuid4()); gid[nm] = i
    out.append(f"""insert into center.groups(id,centre_id,name,stage,grade,subject,teacher_id,room_id,days,start_time,end_time,capacity,price)
values ('{i}','{cid}',{esc(nm)},{esc(st)},{esc(gr)},{esc(subj)},'{tid[te]}','{rid[rm]}',array[{','.join(map(str,days))}],'{s}','{e}',{cap},{price});""")

first = ["محمد","أحمد","مصطفى","يوسف","كريم","عمر","علي","حسن","إبراهيم","زياد","مازن","أنس","طارق","خالد","سيف",
         "مريم","سارة","نور","هبة","ياسمين","مروة","دينا","أمنة","سلمى","ريهام","فاطمة","جنى","ملك","رنا","شهد"]
last = ["عبد الرحمن","السيد","فؤاد","شعبان","الغزالي","منصور","حسنين","عبد الله","الشريف","رمضان","سالم","فهمي",
        "الطحاوي","بدوي","الحلواني","النجار","سليمان","عرفة","الجندي","الشامي"]
random.seed(7)
targets = {"أولى ثانوي — أحياء (أ)": 31, "أولى ثانوي — أحياء (ب)": 27, "تانية ثانوي — أحياء": 45,
           "تالتة ثانوي — أحياء": 38, "أولى ثانوي — كيمياء": 40, "تانية ثانوي — فيزياء": 33,
           "تالتة إعدادي — رياضيات": 22, "تانية إعدادي — علوم": 18, "تالتة ثانوي — لغة عربية": 26}
group_grade = {g[0]: g[2] for g in groups}
grade_need = {}
for gname, want in targets.items():
    gr = group_grade[gname]
    grade_need[gr] = grade_need.get(gr, 0) + want + 2

students = []
by_grade = {}
random.seed(11)
for gr, need in grade_need.items():
    stage = "إعدادي" if "إعدادي" in gr else "ثانوي"
    for _ in range(need):
        nm = random.choice(first) + " " + random.choice(last)
        sid = str(uuid.uuid4())
        students.append((sid, nm, gr, stage))
        by_grade.setdefault(gr, []).append(sid)

for idx, (sid, nm, gr, st) in enumerate(students, 1):
    out.append(f"""insert into center.students(id,centre_id,name,phone,parent_phone,stage,grade,code) values
('{sid}','{cid}',{esc(nm)},'010{random.randint(10000000,99999999)}','011{random.randint(10000000,99999999)}',{esc(st)},{esc(gr)},'S-{idx:04d}');""")

# كل طالب في 2-3 مجموعات من صفه
load = {}
subj_of = {g[0]: g[3] for g in groups}
seen = set()   # (student, subject) — الطالب ميتسجلش مرتين في نفس المادة
for gname, want in targets.items():
    gr = group_grade[gname]
    subj = subj_of[gname]
    pool = sorted(by_grade[gr], key=lambda sid: (load.get(sid, 0), sid))
    picked = [sid for sid in pool if load.get(sid, 0) < 3 and (sid, subj) not in seen][:want]
    for sid in picked: seen.add((sid, subj))
    for sid in picked:
        load[sid] = load.get(sid, 0) + 1
        out.append(f"insert into center.enrollments(centre_id,student_id,group_id,status) values ('{cid}','{sid}','{gid[gname]}','مسجل') on conflict do nothing;")
    # قايمة انتظار: طلاب من نفس الصف مش في المجموعة
    if gname == "تانية ثانوي — أحياء":
        for sid in [x for x in by_grade[gr] if x not in picked][:2]:
            out.append(f"insert into center.enrollments(centre_id,student_id,group_id,status) values ('{cid}','{sid}','{gid[gname]}','انتظار') on conflict do nothing;")

# today's sessions + attendance (today = Sunday 2026-12-27)
today = date(2026, 12, 27)
sess = []
for gname, _, _, _, _, _, days, s, e, *_ in groups:
    if 1 in days:
        sess.append((gname, s, e))
for gname, s, e in sess:
    sid = str(uuid.uuid4())
    out.append(f"""insert into center.sessions(id,centre_id,group_id,session_date,start_time,end_time,room_id,status)
values ('{sid}','{cid}','{gid[gname]}','{today}','{s}','{e}','{rid[[g[5] for g in groups if g[0]==gname][0]]}','مجدولة');""")
    enrolled = [e2 for e2 in []]
    # mark attendance for enrolled students of this group
    out.append(f"""insert into center.attendance(centre_id,session_id,student_id,status)
select '{cid}','{sid}',en.student_id,
  case when (row_number() over (order by en.student_id)) % 9 = 0 then 'غائب'
       when (row_number() over (order by en.student_id)) % 7 = 0 then 'متأخر' else 'حاضر' end
from center.enrollments en where en.group_id='{gid[gname]}' and en.status='مسجل';""")

# exams
def exam(title, d, s, e, gnames):
    eid = str(uuid.uuid4())
    gids = ",".join("'%s'" % gid[g] for g in gnames)
    out.append(f"""insert into center.exams(id,centre_id,title,exam_date,start_time,end_time,group_ids)
values ('{eid}','{cid}',{esc(title)},'{d}','{s}','{e}',array[{gids}]::uuid[]);""")
    return eid

e1 = exam("امتحان نصف الترم — أحياء أولى ثانوي", "2026-12-30", "10:00", "12:00",
          ["أولى ثانوي — أحياء (أ)", "أولى ثانوي — أحياء (ب)"])
e2 = exam("امتحان الشهر — كيمياء أولى ثانوي", "2026-12-31", "09:00", "11:00",
          ["أولى ثانوي — كيمياء"])

# committees for e1: distribute its two groups' students across قاعة ١ and قاعة ٢ (30 each)
def committees(eid, gnames, room_names):
    studs = []
    for g in gnames:
        studs.append(gid[g])
    arr = ",".join("'%s'" % x for x in studs)
    # collect student ids per group, deterministic
    return arr

# توزيع طلاب الامتحان على قاعتين بحسب السعة (30 + 28)
tlist = [tid[t[0]] for t in teachers]
co_ids = []
for idx, (rname, cap, off) in enumerate([("قاعة ١", 30, 0), ("قاعة ٢", 30, 30)]):
    coid = str(uuid.uuid4()); co_ids.append(coid)
    out.append(f"""insert into center.committees(id,centre_id,exam_id,room_id,name,capacity,chief_teacher_id)
values ('{coid}','{cid}','{e1}','{rid[rname]}',{esc(rname)},{cap},'{tlist[idx]}');""")
    out.append(f"""insert into center.committee_students(centre_id,committee_id,student_id)
select '{cid}','{coid}',s.sid from (
  select distinct en.student_id as sid from center.enrollments en
  where en.group_id in ('{gid["أولى ثانوي — أحياء (أ)"]}','{gid["أولى ثانوي — أحياء (ب)"]}') and en.status='مسجل'
  order by en.student_id
) s order by s.sid offset {off} limit 30;""")
    out.append(f"""insert into center.invigilators(centre_id,committee_id,teacher_id,role)
values ('{cid}','{coid}','{tlist[idx]}','رئيس لجنة'),('{cid}','{coid}','{tlist[idx+2]}','مراقب');""")

sql("\n".join(out))
print("seeded rows:", len(out))
print("centre:", cid)
