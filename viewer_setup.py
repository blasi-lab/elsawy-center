import json, urllib.request, urllib.error

REF = "iuxyxgvuhxurdgpididu"
URL = "https://%s.supabase.co" % REF
SVC = open('/tmp/service.txt').read().strip()
MGMT = open('/home/sandbox/.vault/supabase-access-token-full-access-99629c/password').read().strip()

def sql(q):
    req = urllib.request.Request('https://api.supabase.com/v1/projects/%s/database/query' % REF,
        data=json.dumps({'query': q}).encode(),
        headers={'Authorization': 'Bearer ' + MGMT, 'Content-Type': 'application/json'}, method='POST')
    try:
        return json.loads(urllib.request.urlopen(req, timeout=90).read() or b'[]')
    except urllib.error.HTTPError as e:
        raise SystemExit('SQL ERR %s: %s' % (e.code, e.read().decode()[:800]))

def api(path, body=None, method='POST'):
    h = {'Authorization': 'Bearer ' + SVC, 'apikey': SVC, 'Content-Type': 'application/json'}
    req = urllib.request.Request(URL + path, data=json.dumps(body).encode() if body else None, headers=h, method=method)
    try:
        t = urllib.request.urlopen(req, timeout=60).read().decode()
        return json.loads(t) if t.strip() else None
    except urllib.error.HTTPError as e:
        raise SystemExit('HTTP %s %s -> %s' % (e.code, path, e.read().decode()[:500]))

# 1) الدور الجديد
sql("""
alter table center.profiles drop constraint if exists profiles_role_check;
alter table center.profiles add constraint profiles_role_check check (role in ('owner','secretary','teacher','viewer'));
""")

# 2) السنتر التجريبي
demo = sql("select id from center.centres where is_demo limit 1")
if not demo:
    raise SystemExit('مفيش سنتر تجريبي')
cid = demo[0]['id']
print('demo centre', cid)

# 3) حساب العرض
EMAIL, PASS = 'viewer@elsawy.center', 'Viewer-2027'
users = api('/auth/v1/admin/users?per_page=200', method='GET') or {}
found = [u for u in users.get('users', []) if u.get('email') == EMAIL]
if found:
    uid = found[0]['id']
    api('/auth/v1/admin/users/' + uid, {'password': PASS, 'email_confirm': True}, method='PUT')
else:
    u = api('/auth/v1/admin/users', {'email': EMAIL, 'password': PASS, 'email_confirm': True,
                                     'user_metadata': {'full_name': 'عرض فقط'}})
    uid = u['id']
print('viewer user', uid)

sql("""
insert into center.profiles(id, centre_id, full_name, role)
values ('%s', '%s', 'عرض فقط', 'viewer')
on conflict (id) do update set centre_id = '%s', role = 'viewer', full_name = 'عرض فقط';
""" % (uid, cid, cid))

print(sql("select id, role, centre_id from center.profiles where role = 'viewer'"))
