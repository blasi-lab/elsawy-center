import json, urllib.request, urllib.error

REF = "iuxyxgvuhxurdgpididu"
URL = "https://%s.supabase.co" % REF
ANON = open('/tmp/anon.txt').read().strip()

def post(path, body, token):
    req = urllib.request.Request(URL + path, data=json.dumps(body).encode(),
        headers={'apikey': ANON, 'Authorization': 'Bearer ' + token, 'Content-Type': 'application/json',
                 'Accept-Profile': 'center', 'Content-Profile': 'center'}, method='POST')
    try:
        return urllib.request.urlopen(req, timeout=30).status, urllib.request.urlopen(req, timeout=30).read().decode()[:200]
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]

def get(path, token):
    req = urllib.request.Request(URL + path, headers={'apikey': ANON, 'Authorization': 'Bearer ' + token, 'Accept-Profile': 'center'})
    try:
        return urllib.request.urlopen(req, timeout=30).status, urllib.request.urlopen(req, timeout=30).read().decode()[:300]
    except urllib.error.HTTPError as e:
        return e.code, e.read().decode()[:300]

def login(email, pwd):
    req = urllib.request.Request(URL + '/auth/v1/token?grant_type=password',
        data=json.dumps({'email': email, 'password': pwd}).encode(),
        headers={'apikey': ANON, 'Content-Type': 'application/json'}, method='POST')
    return json.loads(urllib.request.urlopen(req).read())['access_token']

# 1) حساب العرض: قراءة مسموحة وكتابة مرفوضة
v = login('viewer@elsawy.center', 'Viewer-2027')
print('viewer read rooms:', get('/rest/v1/rooms?select=id&limit=1', v))
print('viewer insert room:', post('/rest/v1/rooms', {'name': 'اختبار', 'capacity': 10}, v))
print('viewer insert student:', post('/rest/v1/students', {'name': 'اختبار'}, v))

# 2) حساب صاحب السنتر: يدخل ويشوف سنتره الفاضي
pwd = open('/tmp/owner_pwd').read().strip()
o = login('blasi3336@gmail.com', pwd)
print('owner profile:', get('/rest/v1/profiles?select=role,centre_id', o))
print('owner centre:', get('/rest/v1/centres?select=name,is_demo', o))
print('owner rooms:', get('/rest/v1/rooms?select=id', o))
