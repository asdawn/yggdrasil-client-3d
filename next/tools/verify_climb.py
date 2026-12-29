"""Run targeted 3D client checks in a disposable server world."""
from pathlib import Path
import argparse
import os
import re
import shutil
import sqlite3
import subprocess
import sys
import tempfile
import threading
from pc3d_project import stage_project, ROOT, CORE


def seed_entrance(command, world, plan):
    # Let the server initialize the schema in this disposable world. A normal
    # restart loads the event via the same path as a saved treasure map.
    with subprocess.Popen(command+["-init"], cwd=CORE, stderr=subprocess.PIPE,
                          text=True, encoding="utf8") as initial:
        try:
            line = initial.stderr.readline()
            if "127.0.0.1:" not in line:
                raise RuntimeError(line)
        finally:
            initial.terminate()
            initial.wait()
    with sqlite3.connect(world/"world.sqlite") as db:
        db.execute("INSERT INTO maze_event(world,id,map_key,x,y,plan,expires) "
                   "VALUES('next',830000,'grassland',30,32,?,unixepoch()+3600)", (plan,))
    db.close()


def seed_vault(db):
    # Both directions at capacity, plus one excess potion that must stay put.
    rows = [(813040, 2100002, 40, 1, 98), (813041, 2100013, 41, 1, 5),
            (813042, 2000003, 42, 1, 16), (813104, 2100002, 4, 11, 1),
            (813105, 2100002, 5, 11, 1), (813212, 2100013, 12, 12, 94),
            (813213, 2000003, 13, 12, 983)]
    rows.extend((814000+i, 2100021, i, 12, 99) for i in range(48) if i not in (12, 13))
    # Shop potions and field materials have zero durability. SQLite's legacy
    # defaults of 1000/1000 intentionally prevent a plain-stack merge.
    db.executemany("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) "
                   "SELECT ?,cid,?,?,1,0,?,?,0,0 FROM roster", rows)


def seed_books(db):
    result = db.execute("UPDATE roster SET map_key='royalia',x=46,y=34,level=9,kit=0,"
                        "beasts=10,fangs=5 WHERE job=1")
    if result.rowcount != 1:
        raise RuntimeError("Expected one disposable level-9 sword wielder")
    seed_full_locker(db)


def seed_full_locker(db):
    # The locker uses bag revision numbers as server-side slots. Reserve a
    # disjoint range for these test items, away from the next transfer.
    db.executemany("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) "
                   "SELECT ?,cid,1001002,?,1,0,3,1,1000,1000 FROM roster",
                   [(815000+i,500+i) for i in range(48)])


STARTER_JOBS = {"--check-starter": 2, "--check-starter-elf": 3, "--check-starter-hero": 90}
MAZE_MODES = ("--check-maze", "--check-drops", "--check-auto-loot")


def seed_role(db, mode):
    if mode in STARTER_JOBS:
        return  # Real creation entitlement, with no test grants.
    if mode in ("--check-mentor", "--check-mentor-hero"):
        hero = mode == "--check-mentor-hero"
        values = (22,398,299,199,99,90) if hero else (21,40,0,30,20,1)
        updated = db.execute("UPDATE roster SET map_key='royalia',x=37,y=30,level=?,str_n=?,agi_n=?,vit_n=?,spi_n=?,bag_rev=bag_rev+1 WHERE job=?", values)
        if updated.rowcount != 1:
            raise RuntimeError("Expected one mentor visitor")
        db.execute("UPDATE wallet SET coin=65000,rev=rev+1")
        if hero:
            free = sorted(set(range(48))-{row[0] for row in db.execute("SELECT slot FROM holding WHERE container=1")})
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) SELECT 810050,cid,2000050,?,1,1,1,1,0,0 FROM roster",(free[0],))
    elif mode == "--check-offhand":
        result = db.execute("UPDATE roster SET map_key='royalia',x=27,y=35,level=40,kit=15,bag_rev=bag_rev+1 WHERE job=1")
        if result.rowcount != 1:
            raise RuntimeError("Expected a shield bearer")
        for i,tpl in enumerate((1011022,1021025)):
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur,grade) "
                       "SELECT ?,cid,?,?,1,0,1,1,1000,1000,1 FROM roster",(828000+i,tpl,20+i))
    elif mode == "--check-field-guard":
        result = db.execute("UPDATE roster SET map_key='arcana',x=68,y=40,level=195,bag_rev=bag_rev+1 WHERE job=2")
        if result.rowcount != 1:
            raise RuntimeError("Expected one mage at the vault for elite armour")
        # Same templates, different qualities and binding rules.
        rows = [(1077155,6),(1078195,6),(1077155,2),(1078195,3)]
        for i,(tpl,grade) in enumerate(rows):
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur,grade) "
                       "SELECT ?,cid,?,?,1,0,1,1,1000,1000,? FROM roster",(827000+i,tpl,20+i,grade))
    elif mode == "--check-spine":
        result = db.execute("UPDATE roster SET map_key='sylvan',x=68,y=40,level=40,bag_rev=bag_rev+1 WHERE job=3")
        if result.rowcount != 1:
            raise RuntimeError("Expected one archer at the vault")
        db.execute("UPDATE wallet SET coin=2600,rev=rev+1")
        for grade in (0,1):
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur,grade) "
                       "SELECT ?,cid,1074040,?,1,0,1,1,1000,1000,? FROM roster",
                       (824000+grade,20+grade,grade))
        for i,tpl in enumerate([2000031,2000032,2000008]):
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) "
                       "SELECT ?,cid,?,?,1,1,1,?,0,0 FROM roster",(824002+i,tpl,22+i,2 if i==2 else 1))
    elif mode == "--check-bound-vault":
        result = db.execute("UPDATE roster SET map_key='arcana',x=68,y=40,level=120,bag_rev=bag_rev+1 WHERE job=2")
        if result.rowcount != 1:
            raise RuntimeError("Expected one mage at the vault")
        # High-grade loot, a damaged item, regional gear, a two-socket
        # weapon and the four kinds of bound smith supplies.
        rows = [(1003120,5,10,853,0,0),(1042100,4,11,0,0,0),
                (1076110,1,10,940,0,0),(1077110,2,10,761,0,0),
                (1078110,3,10,750,0,0),(1003080,1,9,438,2000035,2000036)]
        for i, (tpl, grade, plus, dur, first, second) in enumerate(rows):
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur,grade,plus,rune1,rune2) "
                       "SELECT ?,cid,?,?,1,1,1,1,?,1000,?,?,?,? FROM roster",
                       (823000+i,tpl,20+i,dur,grade,plus,first,second))
        for i,tpl in enumerate([2000003,2000004,2000008,2000011]):
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) "
                       "SELECT ?,cid,?,?,1,1,1,?,0,0 FROM roster",(823006+i,tpl,26+i,2+i))
    elif mode == "--check-rune-stacks":
        result = db.execute("UPDATE roster SET map_key='sylvan',x=27,y=35,bag_rev=bag_rev+1 WHERE job=3")
        if result.rowcount != 1:
            raise RuntimeError("Expected one archer for mixed rune stacks")
        db.execute("UPDATE wallet SET coin=1790,rev=rev+1")
        pieces = [(2000031,4,0),(2000008,4,0),(2000032,2,0),(2000032,2,1),
                  (2000008,2,1),(2000031,1,1),(2000031,1,1)]
        for i,(tpl,qty,bind) in enumerate(pieces):
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) "
                       "SELECT ?,cid,?,?,1,?,1,?,0,0 FROM roster",(826000+i,tpl,22+i,bind,qty))
    elif mode in ("--check-pattern", "--check-pattern-hero"):
        hero = mode.endswith("-hero")
        result = db.execute("UPDATE roster SET map_key='royalia',x=27,y=35,bag_rev=bag_rev+1 WHERE job=?", (90 if hero else 1,))
        if result.rowcount != 1:
            raise RuntimeError("Expected one smith visitor for engravings")
        db.execute("UPDATE wallet SET coin=?,rev=rev+1", (5000 if hero else 15000,))
        free = sorted(set(range(48))-{row[0] for row in db.execute("SELECT slot FROM holding WHERE container=1")})
        # With 48 occupied slots the spare rock coupon frees only one
        # slot. The last powder and wind coupon later free two.
        pieces = [(2000009,3,0),(2000008,4,1),(2000022,1,0)] if hero else [(2000009,1,1),(2000009,8,0),(2000008,12,0)]
        for i, slot in enumerate(free if hero else free[:len(pieces)]):
            tpl,qty,bind = pieces[i] if i < len(pieces) else (1001002,1,0)
            dur = 1000 if tpl == 1001002 else 0
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) SELECT ?,cid,?,?,1,?,1,?,?,? FROM roster",
                       (825000+i,tpl,slot,bind,qty,dur,dur))
    elif mode in ("--check-harmony", "--check-harmony-hero", "--check-guard-exchange", "--check-guard-exchange-hero"):
        hero = mode.endswith("-hero")
        result = db.execute("UPDATE roster SET map_key='royalia',x=27,y=35,bag_rev=bag_rev+1 WHERE job=?", (90 if hero else 1,))
        if result.rowcount != 1:
            raise RuntimeError("Expected one smith visitor")
        db.execute("UPDATE wallet SET coin=0,rev=rev+1")
        free = sorted(set(range(48))-{row[0] for row in db.execute("SELECT slot FROM holding WHERE container=1")})
        # Fill all slots. The exchange must reuse a freed slot or top
        # up an existing bound stack. Leave unbound materials untouched.
        if mode.startswith("--check-guard-exchange"):
            pieces = [(2000011,5,1),(2000003,998,1)] if hero else [(2000011,4,1)]
            pieces.append((2000011,5,0))
        else:
            pieces = [(2000003,4,1),(2000004,998,1)] if hero else [(2000003,3,1)]
            pieces.append((2000003,5,0))
        for i, slot in enumerate(free):
            tpl, qty, bind = pieces[i] if i < len(pieces) else (1001002,1,0)
            dur = 1000 if tpl==1001002 else 0
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) SELECT ?,cid,?,?,1,?,1,?,?,? FROM roster",
                       (821000+i,tpl,slot,bind,qty,dur,dur))
    elif mode == "--check-feather":
        result = db.execute("UPDATE roster SET map_key='royalia',x=27,y=35,level=80,bag_rev=bag_rev+1 WHERE job=3")
        if result.rowcount != 1:
            raise RuntimeError("Expected one disposable feather customer")
        db.execute("UPDATE wallet SET coin=20000,rev=rev+1")
        # Two recipes, with one bound feather in a later slot.
        for i, (tpl,qty,bind) in enumerate([(2000010,5,0),(2000010,1,1),(2000008,8,0)]):
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) SELECT ?,cid,?,?,1,?,1,?,0,0 FROM roster",
                       (827000+i,tpl,41+i,bind,qty))
    elif mode == "--check-guard":
        # All 48 slots are occupied. Consuming the whole pattern stack
        # frees exactly one slot. The powder stack must keep one unit.
        result = db.execute("UPDATE roster SET map_key='royalia',x=27,y=35,level=110,bag_rev=bag_rev+1 WHERE job=1")
        if result.rowcount != 1:
            raise RuntimeError("Expected a disposable smith customer")
        db.execute("UPDATE wallet SET coin=200000,rev=rev+1")
        occupied = {row[0] for row in db.execute("SELECT slot FROM holding WHERE container=1")}
        free = sorted(set(range(48))-occupied)
        for i, slot in enumerate(free):
            tpl, qty, bind, dur = [(2000011,2,1,0),(2000008,9,0,0)][i] if i<2 else (1001002,1,0,1000)
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) SELECT ?,cid,?,?,1,?,1,?,?,? FROM roster",
                       (820000+i,tpl,slot,bind,qty,dur,dur))
    elif mode in ("--check-hero-step", "--check-hero-step-hit", "--check-hero-return"):
        spawn = (404,32) if mode == "--check-hero-step-hit" else (17,32)
        level = 80 if mode == "--check-hero-return" else 20
        result = db.execute("UPDATE roster SET map_key='grassland',x=?,y=?,level=?,hp=9999 WHERE job=90", (*spawn,level))
        if result.rowcount != 1:
            raise RuntimeError(f"Expected one level {level} hero")
    elif mode in ("--check-slip", "--check-slip-hit"):
        spawn = (20, 32) if mode == "--check-slip" else (26, 36)
        result = db.execute("UPDATE roster SET map_key='grassland',x=?,y=?,level=40,kit=5,hp=9999 WHERE job=5",spawn)
        if result.rowcount != 1:
            raise RuntimeError("Expected an assassin with the third skill")
    elif mode == "--check-divine":
        result = db.execute("UPDATE roster SET map_key='frostvalley',x=451,y=32,level=160,kit=61,hp=4600 WHERE job=4")
        if result.rowcount != 1:
            raise RuntimeError("Expected one cleric at the ice queen")
    elif mode == "--check-guard-salvage":
        result = db.execute("UPDATE roster SET map_key='royalia',x=48,y=28 WHERE job=2")
        if result.rowcount != 1:
            raise RuntimeError("Expected a disposable mage")
        for slot, tpl, bound, plus, dur in [(20,1078195,1,9,0),(21,1077155,0,0,1000)]:
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur,plus,grade) "
                       "SELECT ?,cid,?,?,1,?,1,1,?,1000,?,6 FROM roster", (824000+slot,tpl,slot,bound,dur,plus))
    elif mode == "--check-weapon-wait":
        result = db.execute("UPDATE roster SET map_key='frostvalley',x=451,y=32,level=160,kit=61,hp=9999 WHERE job=2")
        if result.rowcount != 1:
            raise RuntimeError("Expected one disposable mage at the ice queen")
    elif mode == "--check-combo":
        result = db.execute("UPDATE roster SET map_key='frostvalley',x=451,y=32,level=160,kit=61,hp=9999 WHERE job=5")
        if result.rowcount != 1:
            raise RuntimeError("Expected one disposable assassin")
        # Keep the starting blade so the targeted boss survives both hits.
        for slot in range(3,8):
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) SELECT ?,cid,?,?,1,0,2,1,1000,1000 FROM roster",
                       (824000+slot,1031160+(slot-3)*1000,slot))
    elif mode == "--check-focus":
        result = db.execute("UPDATE roster SET map_key='grassland',x=20,y=32,level=80,kit=29,hp=9999 WHERE job=3")
        if result.rowcount != 1:
            raise RuntimeError("Expected a disposable level-80 elf")
    elif mode == "--check-windstep":
        result = db.execute("UPDATE roster SET map_key='grassland',x=20,y=32,level=40,kit=13,hp=9999 WHERE job=3")
        if result.rowcount != 1:
            raise RuntimeError("Expected a disposable level-40 elf")
    elif mode in ("--check-leap", "--check-meteor", "--check-recovery"):
        job = 1 if mode == "--check-leap" else 2
        result = db.execute("UPDATE roster SET map_key='grassland',x=18,y=32,level=40,kit=5,hp=9999 WHERE job=?", (job,))
        if result.rowcount != 1:
            raise RuntimeError("Expected a disposable level-40 character")
    elif mode == "--check-books":
        seed_books(db)
    else:
        spawn = ("grassland", 30, 32) if mode in MAZE_MODES else ("tower", 48, 32)
        if mode == "--check-boss":
            spawn = ("frostvalley", 449, 32)
        if mode == "--check-sales":
            spawn = ("royalia", 55, 27)
            for i, (tpl, grade, qty, dur) in enumerate(((1064080,2,1,500),(1002020,1,1,1000),(2100001,0,4,0),(1061012,2,1,1000))):
                db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur,grade) SELECT ?,cid,?,?,?,0,1,?,?,?,? FROM roster",
                           (813000+i,tpl,20+i,11+i,qty,dur,1000 if dur else 0,grade))
        if mode == "--check-accessories":
            spawn = ("arcana", 68, 40)
            for i, (tpl, grade) in enumerate(((1061020,2),(1061020,2),(1061025,1),(1062035,2))):
                db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur,grade) SELECT ?,cid,?,?,1,0,1,1,1000,1000,? FROM roster",
                           (812000+i,tpl,20+i,grade))
        if mode == "--check-vault":
            spawn = ("arcana", 68, 40)
            seed_vault(db)
        result = db.execute("UPDATE roster SET map_key=?, x=?, y=?, level=200, kit=61, hp=9999 WHERE job=2",spawn)
        if result.rowcount != 1:
            raise RuntimeError("Expected one disposable mage")
        if mode == "--check-sales":
            db.execute("UPDATE roster SET hp=1500 WHERE job=2")
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty) SELECT 813004,cid,2100002,24,1,1,1,1 FROM roster")
        db.execute("UPDATE holding SET tpl=1003200 WHERE slot=1 AND container=2")
        for slot in range(3,8):
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) SELECT ?,cid,?,?,1,0,2,1,1000,1000 FROM roster",
                       (810000+slot,1031200+(slot-3)*1000,slot))
        db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty) SELECT 810010,cid,2100003,1,1,1,1,99 FROM roster")
        if mode == "--check-hazard":
            # The ordinary floor-six checkpoint unlocks a floor-seven restart.
            db.execute("UPDATE roster SET kit=kit|128 WHERE job=2")
        if mode == "--check-rings":
            for i in range(3):
                db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) SELECT ?,cid,?,?,1,0,1,1,1000,1000 FROM roster",
                           (812000+i,1061001+i,42+i))
    if mode == "--check-auto-loot":
        seed_full_locker(db)
        db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) SELECT 812000,cid,1061001,42,1,0,1,1,1000,1000 FROM roster")
    if mode in ("--check-books", "--full-bag", "--check-vault", "--check-auto-loot"):
        used = {r[0] for r in db.execute("SELECT slot FROM holding WHERE container=1")}
        for slot in sorted(set(range(48))-used):
            db.execute("INSERT INTO holding(iid,cid,tpl,slot,rev,bind,container,qty,dur,max_dur) SELECT ?,cid,1001002,?,1,0,1,1,1000,1000 FROM roster",
                       (811000+slot,slot))


def check(mode="", shots=None):
    maze = mode in MAZE_MODES
    job = 1 if mode in ("--check-books", "--check-leap", "--check-guard", "--check-mentor") else (3 if mode in ("--check-rune-stacks", "--check-spine", "--check-windstep", "--check-focus") else 2)
    if mode in STARTER_JOBS:
        job = STARTER_JOBS[mode]
    elif mode == "--check-feather":
        job = 3
    elif mode in ("--check-mentor-hero","--check-harmony-hero","--check-pattern-hero","--check-guard-exchange-hero","--check-hero-step","--check-hero-step-hit","--check-hero-return"):
        job = 90
    elif mode in ("--check-harmony","--check-pattern","--check-offhand","--check-guard-exchange"):
        job = 1
    elif mode == "--check-divine":
        job = 4
    elif mode in ("--check-combo", "--check-slip", "--check-slip-hit"):
        job = 5
    expected = {**{key: f"STARTER SUPPLIES PASS {value} " for key, value in STARTER_JOBS.items()},
                "--check-field-guard": "FIELD GUARD VAULT PASS",
                "--check-weapon-wait": "WEAPON WAIT PASS",
                "--check-guard-salvage": "GUARD POWDER PASS",
                "--check-hero-return": "HERO RETURN PASS",
                "--check-hero-step": "HERO STEP PASS empty", "--check-hero-step-hit": "HERO STEP PASS hit",
                "--check-accessories": "ACCESSORIES PASS",
                "--check-sales": "FIELD SALES PASS",
                "--check-offhand": "OFFHAND PASS",
                "--check-feather": "FEATHER FORGE PASS",
                "--check-rune-stacks": "RUNE STACK PASS",
                "--check-pattern": "PATTERN PASS 1 ", "--check-pattern-hero": "PATTERN PASS 90 ",
                "--check-divine": "DIVINE PARTY PASS", "--check-spine": "SPINE BOW PASS", "--check-slip": "SLIP PASS empty", "--check-slip-hit": "SLIP PASS hit",
                "--check-combo": "COMBO CAST PASS", "--check-bound-vault": "BOUND VAULT PASS",
                "--check-harmony": "HARMONY PASS 1 ", "--check-harmony-hero": "HARMONY PASS 90 ",
                "--check-guard-exchange": "GUARD EXCHANGE PASS 1 ", "--check-guard-exchange-hero": "GUARD EXCHANGE PASS 90 ",
                "--check-mentor": "MENTOR PASS 1 ", "--check-mentor-hero": "MENTOR PASS 90 ", "--check-guard": "GUARD FORGE PASS", "--check-focus": "FOCUS SHOT PASS", "--check-recovery": "BASIC RETRY PASS", "--check-windstep": "WINDSTEP PASS", "--check-meteor": "METEOR PASS", "--check-leap": "LEAP LANDING PASS", "--check-hazard": "TOWER HAZARD PASS", "--check-books": "BOOK LOCKER PASS", "--check-boss": "BOSS MARKER PASS", "--check-rings": "RINGS PASS", "--check-maze": "MAZE LOOT PASS",
                "--check-auto-loot": "AUTO LOOT PASS",
                "--check-drops": "DENSE LOOT PASS", "--check-vault": "VAULT STACK PASS"}.get(mode, "CLIMB PASS")
    engine = os.getenv("GODOT_BIN") or shutil.which("godot") or ROOT.parent/"builds/toolchain/godot/Godot_v4.4.1-stable_win64_console.exe"
    with tempfile.TemporaryDirectory() as tmp, tempfile.TemporaryDirectory(dir=ROOT/"src", prefix=".climb-") as project:
        tmp, project = Path(tmp), Path(project)
        stage_project(project)
        script = project/"online_check.gd"
        src = script.read_text(encoding="utf8")
        cutoff = src.index("\tgate.switch_account.pressed.emit()", src.index("func run(host)"))
        test = Path(__file__).with_name("tower_check.gd.inc").read_text(encoding="utf8")
        for fixture in ("maze_check.gd.inc", "vault_stack_check.gd.inc", "boss_check.gd.inc", "book_check.gd.inc", "leap_check.gd.inc", "guard_check.gd.inc", "mentor_check.gd.inc"):
            test += "\n" + Path(__file__).with_name(fixture).read_text(encoding="utf8")
        script.write_text(src[:cutoff] + test, encoding="utf8")
        binary = tmp/"server.exe"
        subprocess.run(["go", "build", "-mod=readonly", "-o", binary, "./cmd/next-server"], cwd=CORE/"src/server", check=True)
        world = tmp/"world"
        command = [binary,"-savedb",world,"-listen","127.0.0.1:0","-terrain3d",project/"maps/royalia.json"]
        if maze:
            seed_entrance(command, world, "7" if mode == "--check-drops" else "07")
        else:
            command.append("-init")
        with subprocess.Popen(command,
                              cwd=CORE,stderr=subprocess.PIPE,text=True,encoding="utf8") as server:
            try:
                line = server.stderr.readline()
                addr = re.search(r"127\.0\.0\.1:\d+",line)
                if not addr:
                    raise RuntimeError(line)
                threading.Thread(target=shutil.copyfileobj,args=(server.stderr,sys.stderr),daemon=True).start()
                args = [engine,"--path",project]
                if shots:
                    shots.mkdir(parents=True, exist_ok=True)
                    args.extend(["--windowed","--position","-2400,0","--resolution","1280x720","--audio-driver","Dummy"])
                else:
                    args.append("--headless")
                args.extend(["--","--server="+addr.group(),"--verify-online",f"--job={job}"])
                if mode in STARTER_JOBS and job != 2:
                    args.append("--satchel")
                if shots:
                    args.append("--shots="+str(shots.resolve()))
                if mode:
                    args.append(mode)
                env = dict(os.environ, APPDATA=str(tmp), XDG_DATA_HOME=str(tmp))
                with subprocess.Popen(args,env=env,stdout=subprocess.PIPE,stderr=subprocess.STDOUT,text=True,encoding="utf8",errors="replace") as client:
                    timer = threading.Timer(900,client.kill)
                    timer.start()
                    passed, failed = False, False
                    try:
                        for line in client.stdout:
                            print(line,end="",flush=True)
                            failed |= "ERROR:" in line
                            if "SCRIPT ERROR:" in line:
                                client.terminate()
                                print(client.communicate(timeout=10)[0], end="")
                                return 1
                            if "SEED ALLY" in line and mode in ("--check-boss","--check-divine"):
                                with sqlite3.connect(world/"world.sqlite") as db:
                                    stats = (451,31,160,3900) if mode == "--check-divine" else (451,32,200,9999)
                                    result = db.execute("UPDATE roster SET map_key='frostvalley', x=?, y=?, level=?, hp=? WHERE job=1", stats)
                                    if result.rowcount != 1:
                                        raise RuntimeError("Expected a second player")
                                db.close()
                                (project/"ally.txt").touch()
                            if "SEED CLIMB" in line:
                                with sqlite3.connect(world/"world.sqlite") as db:
                                    seed_role(db, mode)
                                db.close()
                                (project/"ready.txt").touch()
                            passed |= expected in line
                        return client.wait() or int(failed or not passed)
                    finally:
                        timer.cancel()
                        if client.poll() is None:
                            client.kill()
            finally:
                server.terminate()
                server.wait()


if __name__=="__main__":
    parser = argparse.ArgumentParser(description=__doc__)
    modes = parser.add_mutually_exclusive_group()
    modes.add_argument("--full-bag", dest="mode", action="store_const", const="--full-bag", help="Fill all 48 slots and verify tower rewards go to the locker")
    modes.add_argument("--check-rings", dest="mode", action="store_const", const="--check-rings", help="Exercise both ring slots at camp instead of climbing")
    modes.add_argument("--check-accessories", dest="mode", action="store_const", const="--check-accessories", help="Check duplicate rings, crest, luck, replacement and powder at the city")
    modes.add_argument("--check-sales", dest="mode", action="store_const", const="--check-sales", help="Sell a cape, an off-class bow and a partial potion stack by quote")
    for option in STARTER_JOBS:
        modes.add_argument(option, dest="mode", action="store_const", const=option, help="Claim starter potions in the birth town via the empty potion shortcut")
    modes.add_argument("--check-maze", dest="mode", action="store_const", const="--check-maze", help="Enter a restored two-floor maze, defeat the lord and pick up evacuated loot")
    modes.add_argument("--check-rune-stacks", dest="mode", action="store_const", const="--check-rune-stacks", help="Verify explicit and automatic stacks with mixed bound rune materials")
    modes.add_argument("--check-pattern", dest="mode", action="store_const", const="--check-pattern", help="Verify six optional smith recipes, materials, binding and paired outputs")
    modes.add_argument("--check-pattern-hero", dest="mode", action="store_const", const="--check-pattern-hero", help="Verify two-output inventory limits with a hero at the smith")
    modes.add_argument("--check-divine", dest="mode", action="store_const", const="--check-divine", help="Cast the six cleric skills in an online party at the ice queen")
    modes.add_argument("--check-field-guard", dest="mode", action="store_const", const="--check-field-guard", help="Verify the two elite guard items, original qualities, binding and both vaults")
    modes.add_argument("--check-offhand", dest="mode", action="store_const", const="--check-offhand", help="Check a shield, a two-handed replacement, paired unequip and salvage")
    modes.add_argument("--check-spine", dest="mode", action="store_const", const="--check-spine", help="Verify both spine bow grades through binding, two sockets, storage and relog")
    modes.add_argument("--check-bound-vault", dest="mode", action="store_const", const="--check-bound-vault", help="Verify personal storage for bound gear, sockets and smith supplies")
    modes.add_argument("--check-vault", dest="mode", action="store_const", const="--check-vault", help="Merge personal and shared vault stacks and verify a full bag after relog")
    modes.add_argument("--check-drops", dest="mode", action="store_const", const="--check-drops", help="Clear a maze and pick up more than one page at the entrance")
    modes.add_argument("--check-auto-loot", dest="mode", action="store_const", const="--check-auto-loot", help="Fill both stores and free a bag slot after automatic pickup was refused")
    modes.add_argument("--check-boss", dest="mode", action="store_const", const="--check-boss", help="Swap two players under a real boss telegraph")
    modes.add_argument("--check-books", dest="mode", action="store_const", const="--check-books", help="Try a hunt book with both grids full, free space and retry")
    modes.add_argument("--check-recovery", dest="mode", action="store_const", const="--check-recovery", help="Left-click before a meteor lands and verify busy recovery")
    modes.add_argument("--check-weapon-wait", dest="mode", action="store_const", const="--check-weapon-wait", help="Verify an early left click during a weapon interval and the next automatic basic")
    modes.add_argument("--check-guard-salvage", dest="mode", action="store_const", const="--check-guard-salvage", help="Preview, cancel and salvage two eligible guard items in a disposable bag")
    modes.add_argument("--check-mentor", dest="mode", action="store_const", const="--check-mentor", help="Buy dew and reassign attributes at the capital mentor")
    modes.add_argument("--check-mentor-hero", dest="mode", action="store_const", const="--check-mentor-hero", help="Reassign compressed hero history without losing pending points")
    modes.add_argument("--check-harmony", dest="mode", action="store_const", const="--check-harmony", help="Exchange three bound tower shards at the capital smith")
    modes.add_argument("--check-harmony-hero", dest="mode", action="store_const", const="--check-harmony-hero", help="Merge a harmony gem into the hero's full bag")
    modes.add_argument("--check-guard-exchange", dest="mode", action="store_const", const="--check-guard-exchange", help="Trade four bound guard patterns for a harmony shard")
    modes.add_argument("--check-guard-exchange-hero", dest="mode", action="store_const", const="--check-guard-exchange-hero", help="Add a harmony shard to the hero's full bag")
    modes.add_argument("--check-guard", dest="mode", action="store_const", const="--check-guard", help="Forge a bound guard item with no spare bag slot in a temporary world")
    modes.add_argument("--check-feather", dest="mode", action="store_const", const="--check-feather", help="Craft two forest cloaks and verify material priority, fees and first-wear binding")
    modes.add_argument("--check-slip", dest="mode", action="store_const", const="--check-slip", help="Cross empty ground with Shadow Step without gaining points")
    modes.add_argument("--check-slip-hit", dest="mode", action="store_const", const="--check-slip-hit", help="Strike a wolf between the start and landing")
    modes.add_argument("--check-hero-return", dest="mode", action="store_const", const="--check-hero-return", help="Use a level 80 hero's star pin and verify its removal")
    modes.add_argument("--check-hero-step", dest="mode", action="store_const", const="--check-hero-step", help="Cross empty ground diagonally with a level 20 hero")
    modes.add_argument("--check-hero-step-hit", dest="mode", action="store_const", const="--check-hero-step-hit", help="Hit a quarry lizard with the hero's ground step")
    modes.add_argument("--check-combo", dest="mode", action="store_const", const="--check-combo", help="Use smoke and a multi-hit skill to charge the assassin finisher against the ice queen")
    modes.add_argument("--check-focus", dest="mode", action="store_const", const="--check-focus", help="Build focus, bind piercing shot and confirm consumption at release")
    modes.add_argument("--check-windstep", dest="mode", action="store_const", const="--check-windstep", help="Right-click clear ground with the elf's fourth skill")
    modes.add_argument("--check-meteor", dest="mode", action="store_const", const="--check-meteor", help="Verify a delayed meteor at the server's committed location")
    modes.add_argument("--check-leap", dest="mode", action="store_const", const="--check-leap", help="Right-click a grassland enemy and verify the server landing")
    modes.add_argument("--check-hazard", dest="mode", action="store_const", const="--check-hazard", help="Check tower shock and horn timing from the floor-seven checkpoint")
    parser.add_argument("--shots", type=Path, help="Save screenshots of the selected live check")
    opts = parser.parse_args()
    visual_modes = ("--check-field-guard", "--check-rune-stacks", "--check-pattern", "--check-pattern-hero", "--check-divine", "--check-spine", "--check-slip", "--check-slip-hit", "--check-combo", "--check-bound-vault", "--check-harmony", "--check-harmony-hero",
                    "--check-boss", "--check-books", "--check-hazard", "--check-leap", "--check-meteor", "--check-guard-salvage",
                    "--check-guard-exchange", "--check-guard-exchange-hero",
                    "--check-hero-step", "--check-hero-step-hit", "--check-hero-return",
                    "--check-focus", "--check-guard", "--check-feather", "--check-offhand", "--check-accessories", "--check-sales", "--check-mentor", "--check-mentor-hero", "--check-windstep")
    if opts.shots and opts.mode not in visual_modes and opts.mode not in STARTER_JOBS:
        parser.error("--shots requires one of " + ", ".join(visual_modes))
    sys.exit(check(opts.mode, opts.shots))
