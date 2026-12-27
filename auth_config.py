import json, urllib.request

REF = 'iuxyxgvuhxurdgpididu'
T = open('/home/sandbox/.vault/supabase-access-token-full-access-99629c/password').read().strip()

def req(method, path, body=None):
    r = urllib.request.Request('https://api.supabase.com/v1' + path,
        data=json.dumps(body).encode() if body else None,
        headers={'Authorization': 'Bearer ' + T, 'Content-Type': 'application/json'}, method=method)
    return json.loads(urllib.request.urlopen(r, timeout=60).read())

cur = req('GET', '/projects/%s/config/auth' % REF)
allow = cur.get('uri_allow_list') or ''
add = 'https://blasi-lab.github.io/elsawy-center/**'
if add not in allow:
    allow = (allow + ',' + add) if allow else add
out = req('PATCH', '/projects/%s/config/auth' % REF, {'uri_allow_list': allow})
print('site_url:', out.get('site_url'))
print('allow:', out.get('uri_allow_list'))
