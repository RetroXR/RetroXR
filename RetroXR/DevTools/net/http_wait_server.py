# Local test server for http_wait_probe: 18765 plain, 18766 TLS, 18767 accepts and never speaks.
# Needs a throwaway certificate; pass its folder (Git Bash: MSYS_NO_PATHCONV=1):
#   openssl req -x509 -newkey rsa:2048 -nodes -keyout k.pem -out c.pem -days 5 -subj "/CN=localhost"
#   python http_wait_server.py <folder with c.pem and k.pem>
import sys,socket,ssl,threading,time,hashlib,gzip,random,os
D=sys.argv[1]; held=[]
PAT=random.Random(7).randbytes(65536)
def body(n): return (PAT*(n//65536+1))[:n]
def one(c,tls):
    try:
        if tls: c=ctx.wrap_socket(c,server_side=True)
        b=b""
        while b"\r\n\r\n" not in b:
            x=c.recv(65536)
            if not x: return
            b+=x
        head,rest=b.split(b"\r\n\r\n",1); path=head.split()[1].decode(); p,_,q=path.partition("?"); n=int(q or 0)
        def h(code="200 OK",*e): c.sendall(("HTTP/1.1 %s\r\n%sConnection: close\r\n\r\n"%(code,"".join(i+"\r\n" for i in e))).encode())
        if p=="/silent": held.append(c); time.sleep(60); return
        if p=="/slow": time.sleep(n/1000); j=b'{"tag_name":"v1"}'; h("200 OK","Content-Length: %d"%len(j)); c.sendall(j)
        elif p=="/redir": h("302 Found","Location: /len?%d"%n,"Content-Length: 0")
        elif p=="/redirsilent": h("302 Found","Location: /silent","Content-Length: 0")
        elif p=="/err": d=body(n); h("503 Nope","Content-Length: %d"%n,"X-Sha: "+hashlib.sha256(d).hexdigest()); c.sendall(d)
        elif p=="/post":
            L=[int(l.split(b":")[1]) for l in head.split(b"\r\n") if l.lower().startswith(b"content-length")][0]
            while len(rest)<L:
                x=c.recv(65536)
                if not x: return
                rest+=x; time.sleep(.0005)
            d=hashlib.sha256(rest).hexdigest().encode(); h("200 OK","Content-Length: 64"); c.sendall(d)
        else:
            d=body(n); sha="X-Sha: "+hashlib.sha256(d).hexdigest()
            if p=="/len": h("200 OK","Content-Length: %d"%n,sha); c.sendall(d)
            elif p=="/close": h("200 OK",sha); c.sendall(d)
            elif p=="/gzip": z=gzip.compress(d); h("200 OK","Content-Encoding: gzip","Content-Length: %d"%len(z),sha); c.sendall(z)
            elif p=="/chunked":
                h("200 OK","Transfer-Encoding: chunked",sha); i=0; r=random.Random(3)
                while i<n:
                    k=min(r.randint(1,20000),n-i); c.sendall(b"%x\r\n"%k+d[i:i+k]+b"\r\n"); i+=k
                c.sendall(b"0\r\n\r\n")
            elif p=="/drip":
                h("200 OK","Content-Length: %d"%n,sha); i=0
                while i<n: c.sendall(d[i:i+700]); i+=700; time.sleep(.004)
            elif p=="/half": h("200 OK","Content-Length: %d"%n,sha); c.sendall(d[:n//2]); held.append(c); time.sleep(60); return
            elif p=="/drop": h("200 OK","Content-Length: %d"%n,sha); c.sendall(d[:n//2])
        if tls:
            try: c.unwrap()
            except Exception: pass
    except Exception: pass
    finally:
        try: c.close()
        except Exception: pass
def serve(port,mode):
    s=socket.socket(); s.bind(("127.0.0.1",port)); s.listen(256)
    while True:
        c,_=s.accept()
        if mode=="mute": held.append(c); del held[:-400]; continue
        threading.Thread(target=one,args=(c,mode=="tls"),daemon=True).start()
ctx=ssl.SSLContext(ssl.PROTOCOL_TLS_SERVER); ctx.load_cert_chain(D+"/c.pem",D+"/k.pem")
for a in ((18765,"plain"),(18766,"tls"),(18767,"mute")): threading.Thread(target=serve,args=a,daemon=True).start()
print("up",flush=True); time.sleep(3600)
