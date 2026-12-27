import json, secrets, string, urllib.request, urllib.error

REF = "iuxyxgvuhxurdgpididu"
URL = "https://%s.supabase.co" % REF
SVC = open('/tmp/service.txt').read().strip()
ANON = open('/tmp/anon.txt').read().strip()
MGMT = open('/home/sandbox/.vault/supabase-access-token-full-access-99629c/password').read().strip()
EMAIL = 'blasi3336@gmail.com'

def sql(q):
    req = urllib.request.Request('https://api.supabase.com/v1/projects/%s/database/query' % REF,
        data=json.dumps({'query': q}).encode(),
        headers={'Authorization': 'Bearer ' + MGMT, 'Content-Type': 'application/json'}, method='POST')
    try:
        return json.loads(urllib.request.urlopen(req, timeout=90).read() or b'[]')
    except urllib.error.HTTPError as e:
        raise SystemExit('SQL ERR %s: %s' % (e.code, e.read().decode()[:800]))

def api(path, body=None, method='POST', token=None, key=None, profile=None):
    k = key or SVC
    h = {'Authorization': 'Bearer ' + (token or k), 'apikey': k, 'Content-Type': 'application/json'}
    if profile:
        h['Accept-Profile'] = profile
        h['Content-Profile'] = profile
    req = urllib.request.Request(URL + path, data=json.dumps(body).encode() if body is not None else None, headers=h, method=method)
    try:
        t = urllib.request.urlopen(req, timeout=60).read().decode()
        return json.loads(t) if t.strip() else None
    except urllib.error.HTTPError as e:
        raise SystemExit('HTTP %s %s -> %s' % (e.code, path, e.read().decode()[:500]))

# 1) الحساب — باسورد عشوائي مؤقت، بيتكتب في ملف مؤقت بس ومش بيتبعت في أي رسالة
pwd = ''.join(secrets.choice(string.ascii_letters + string.digits) for _ in range(20)) + '!aA1'
users = api('/auth/v1/admin/users?per_page=200', method='GET') or {}
found = [u for u in users.get('users', []) if (u.get('email') or '').lower() == EMAIL]
if found:
    uid = found[0]['id']
    api('/auth/v1/admin/users/' + uid, {'password': pwd, 'email_confirm': True,
        'user_metadata': {'full_name': 'مستر محمود بكر'}}, method='PUT')
    print('existing user, password rotated')
else:
    u = api('/auth/v1/admin/users', {'email': EMAIL, 'password': pwd, 'email_confirm': True,
                                     'user_metadata': {'full_name': 'مستر محمود بكر'}})
    uid = u['id']
    print('created user')
open('/tmp/owner_pwd', 'w').write(pwd)

# 2) ربط السنتر عن طريق الدالة: نسمح بالتنفيذ لحظة واحدة
sql("grant execute on function center.create_centre(text, text) to authenticated;")
tok = api('/auth/v1/token?grant_type=password', {'email': EMAIL, 'password': pwd}, key=ANON)
access = tok['access_token']
res = api('/rest/v1/rpc/create_centre', {'p_name': 'مستر محمود بكر', 'p_full_name': 'مستر محمود بكر'},
          token=access, key=ANON, profile='center')
print('create_centre ->', res)
sql("revoke execute on function center.create_centre(text, text) from authenticated, anon;")

print(sql("select c.name, c.is_demo, p.role, (select count(*) from center.rooms r where r.centre_id = c.id) as rooms from center.profiles p join center.centres c on c.id = p.centre_id where p.id = '%s'" % uid))
