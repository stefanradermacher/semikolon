import random, sys, os
# The invented tables of the store screenshots. Usage: python3 scripts/screenshot_data.py <folder>
S=sys.argv[1]
def make(path,head,places,products,pay,ship,states,sep,dec,german,broken=False):
    random.seed(11)
    names=["Blumenhaus Sommer","Café Ahorn","Buchladen Seite 7","Radhaus Lindner","Weinkontor Berg","Atelier Nord","Hofladen Wiesel","Optik Klarblick","Bäckerei Morgen","Werkstatt Funke","Papierwelt","Teestube Jasmin"]
    rows=[head]
    for i in range(1,121):
        q=random.randint(1,24); p=random.choice([3.5,8.9,12.0,24.5,49.0,129.0])
        d,m=random.randint(1,28),random.randint(1,11)
        date=f"{d:02}.{m:02}.2026" if german else f"2026-{m:02}-{d:02}"
        plz,city=random.choice(places); art,item=random.choice(products)
        rows.append([f"{10400+i}",date,random.choice(names),plz,city,art,item,str(q),f"{p:.2f}".replace(".",dec),f"{q*p:.2f}".replace(".",dec),random.choice(pay),random.choice(ship),random.choice(states)])
    if broken:
        for n in (4,11,17): rows[n]=rows[n][:-2]
        rows[8]=rows[8]+["Rückfrage"]
    open(path,"w").write("".join(sep.join(r)+"\n" for r in rows))
de=(["Nummer","Datum","Kunde","PLZ","Ort","Artikel-Nr.","Artikel","Menge","Einzelpreis","Betrag","Zahlung","Versand","Status"],
    [("01067","Dresden"),("04109","Leipzig"),("50667","Köln"),("53111","Bonn"),("52062","Aachen"),("06108","Halle")],
    [("000417","Notizbuch"),("000052","Füller"),("001203","Tinte"),("000980","Kalender"),("002114","Schreibtischlampe"),("000066","Ordner")],
    ["Rechnung","Lastschrift","Karte"],["Paket","Abholung","Spedition"],["bezahlt","offen","versendet"])
en=(["Number","Date","Customer","ZIP","City","Item no.","Item","Quantity","Unit price","Total","Payment","Shipping","Status"],
    [("02108","Boston"),("07030","Hoboken"),("01002","Amherst"),("10001","New York"),("06103","Hartford"),("05401","Burlington")],
    [("000417","Notebook"),("000052","Fountain pen"),("001203","Ink"),("000980","Calendar"),("002114","Desk lamp"),("000066","Binder")],
    ["Invoice","Direct debit","Card"],["Parcel","Pickup","Freight"],["paid","open","shipped"])
os.makedirs(S+"/store/de",exist_ok=True); os.makedirs(S+"/store/en",exist_ok=True)
make(S+"/store/de/Bestellungen.csv",*de,";",",",True)
make(S+"/store/de/Lieferungen.csv",*de,";",",",True,broken=True)
make(S+"/store/en/Orders.csv",*en,",",".",False)
make(S+"/store/en/Deliveries.csv",*en,",",".",False,broken=True)

# The second table for the join: one row per customer.
def customers(path,head,cities,groups,sep):
    random.seed(5)
    names=["Blumenhaus Sommer","Café Ahorn","Buchladen Seite 7","Radhaus Lindner","Weinkontor Berg","Atelier Nord","Hofladen Wiesel","Optik Klarblick","Bäckerei Morgen","Werkstatt Funke","Papierwelt","Teestube Jasmin"]
    rows=[head]+[[n,random.choice(cities),random.choice(groups)] for n in names]
    open(path,"w").write("".join(sep.join(r)+"\n" for r in rows))
customers(S+"/store/de/Kunden.csv",["Name","Stadt","Kundengruppe"],["Köln","Düsseldorf","Bonn","Aachen","Leipzig","Dresden"],["Stammkunde","Neukunde","Großkunde"],";")
customers(S+"/store/en/Customers.csv",["Name","City","Segment"],["Boston","Hoboken","Amherst","New York","Hartford","Burlington"],["Regular","New","Key account"],",")
