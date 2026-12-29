"""Bounded arithmetic, offline units/time, explicitly requested online answers."""
import ast
from datetime import datetime
import json
import math
import operator
import re
import threading
import time
from urllib.parse import urlencode
from urllib.request import Request, urlopen
from zoneinfo import ZoneInfo, ZoneInfoNotFoundError
from universal_index import normal
from universal_dictionary import DefinitionNotFound, answer as card, best, dictionary_intent, everything, lookup as dictionary_lookup, sites

OPS={ast.Add:operator.add,ast.Sub:operator.sub,ast.Mult:operator.mul,ast.Div:operator.truediv,ast.Mod:operator.mod,ast.Pow:operator.pow}
FUNCS={k:getattr(math,k) for k in ['sqrt','sin','cos','tan','log','log10','floor','ceil','exp','fabs']}
FUNCS.update(abs=abs,round=round)

def number(value):
    return format(value,'.10g') if isinstance(value,(int,float)) else str(value)

def calculate(expression):
    expression=expression.strip().removeprefix('=').strip().replace('×','*').replace('÷','/').replace('^','**').replace('π','pi')
    if len(expression)>180 or not expression:return None
    expression=re.sub(r'(\d+(?:\.\d+)?)\s*%\s*(?:of|de)\s*',r'(\1/100)*',expression,flags=re.I)
    try:
        tree=ast.parse(expression,mode='eval')
        if sum(1 for _ in ast.walk(tree))>70:return None
        def visit(node):
            if isinstance(node,ast.Expression):return visit(node.body)
            if isinstance(node,ast.Constant) and type(node.value) in (int,float):return node.value
            if isinstance(node,ast.Name) and node.id in {'pi','e','tau'}:return getattr(math,node.id)
            if isinstance(node,ast.UnaryOp) and isinstance(node.op,(ast.UAdd,ast.USub)):return visit(node.operand)*(1 if isinstance(node.op,ast.UAdd) else -1)
            if isinstance(node,ast.BinOp) and type(node.op) in OPS:
                a,b=visit(node.left),visit(node.right)
                if isinstance(node.op,ast.Pow) and (abs(b)>100 or abs(a)>1e12):raise ValueError()
                result=OPS[type(node.op)](a,b)
            elif isinstance(node,ast.Call) and isinstance(node.func,ast.Name) and node.func.id in FUNCS and len(node.args)<=2 and not node.keywords:
                result=FUNCS[node.func.id](*[visit(a) for a in node.args])
            else:raise ValueError()
            if type(result) not in (int,float) or not math.isfinite(result) or abs(result)>1e100:raise ValueError()
            return result
        result=visit(tree)
        # A bare number is not a calculation result.
        if isinstance(tree.body,(ast.Constant,ast.Name)):return None
        return number(result)
    except (ValueError,SyntaxError,TypeError,ZeroDivisionError,OverflowError):return None

# dimension, base factor, default counterpart. Gallons are explicitly US.
UNITS={}
def unit(names,dimension,factor,default,label):
    for name in names.split('|'):UNITS[normal(name)]=(dimension,factor,default,label)
unit('km|kilometres|kilometers|kilometros','length',1000,'mi','km')
unit('m|metres|meters|metros','length',1,'ft','m')
unit('cm|centimetres|centimeters','length',.01,'in','cm')
unit('mm','length',.001,'in','mm')
unit('mi|mile|miles|millas','length',1609.344,'km','mi')
unit('ft|feet|foot|pies','length',.3048,'m','ft')
unit('in|inch|inches|pulgadas','length',.0254,'cm','in')
unit('yd|yards','length',.9144,'m','yd')
unit('kg|kilograms|kilogramos','mass',1,'lb','kg')
unit('g|grams|gramos','mass',.001,'oz','g')
unit('lb|lbs|pounds|libras','mass',.45359237,'kg','lb')
unit('oz|ounces','mass',.028349523125,'g','oz')
unit('l|litre|litres|liters|litros','volume',1,'gal','L')
unit('ml','volume',.001,'fl oz','mL')
unit('gal|gallon|gallons|galones','volume',3.785411784,'l','US gal')
unit('uk gal|imperial gal','volume',4.54609,'l','UK gal')
unit('fl oz','volume',.0295735295625,'ml','US fl oz')
unit('mph','speed',1.609344,'km/h','mph')
unit('km/h|kph|kmh','speed',1,'mph','km/h')
unit('m/s','speed',3.6,'km/h','m/s')
unit('s|sec|seconds|segundos','time',1,'min','s')
unit('min|minutes|minutos','time',60,'h','min')
unit('h|hours|horas','time',3600,'min','h')
unit('gb','data',1e9,'mb','GB');unit('mb','data',1e6,'gb','MB')
unit('gib','data',2**30,'mib','GiB');unit('mib','data',2**20,'gib','MiB')
for names,label in [('c|°c|celsius','°C'),('f|°f|fahrenheit','°F'),('k|kelvin','K')]:unit(names,'temperature',1,'f' if label=='°C' else 'c',label)

def convert(query):
    m=re.fullmatch(r'\s*(-?\d+(?:[.,]\d+)?)\s*([\w° /]+?)(?:\s+(?:to|in|en|a)\s+([\w° /]+))?\s*',query,re.I)
    if not m:return None
    amount=float(m[1].replace(',','.'));source=UNITS.get(normal(m[2]))
    if not source:return None
    target=UNITS.get(normal(m[3] or source[2]))
    if not target or source[0]!=target[0]:return None
    if source[0]=='temperature':
        c=(amount-32)*5/9 if source[3]=='°F' else amount-273.15 if source[3]=='K' else amount
        result=c*9/5+32 if target[3]=='°F' else c+273.15 if target[3]=='K' else c
    else:result=amount*source[1]/target[1]
    return number(result)+' '+target[3]

CURRENCIES={'$':'USD','usd':'USD','dollar':'USD','dollars':'USD','dolar':'USD','dolares':'USD','€':'EUR','eur':'EUR','euro':'EUR','euros':'EUR','£':'GBP','gbp':'GBP','pound':'GBP','libras esterlinas':'GBP','pen':'PEN','sol':'PEN','soles':'PEN','s/':'PEN','jpy':'JPY','yen':'JPY','cny':'CNY','yuan':'CNY','cad':'CAD','aud':'AUD','chf':'CHF','mxn':'MXN','brl':'BRL','inr':'INR'}

# An amount may be grouped for reading: 100 000, 100.000, 1,500,000 or 1.234,50.
AMOUNT=r'(\d{1,3}(?:[ .,]\d{3})+(?:[.,]\d+)?|\d+(?:[.,]\d+)?)'

def parse_amount(text):
    text=text.replace(' ','')
    seps=[c for c in text if c in '.,']
    if not seps:return float(text)
    last=text.rfind(seps[-1])
    # One kind of separator used once, not followed by three digits: a decimal
    # point (2.5, 12,50). Repeated, or followed by three digits: thousands.
    if len(set(seps))==1 and (len(seps)>1 or len(text)-last-1==3):
        return float(text.replace(seps[0],''))
    whole,decimals=text[:last],text[last+1:]
    return float(whole.replace('.','').replace(',','')+'.'+decimals)

# Written the Peruvian way (es_PE): symbol first, comma for thousands and a
# point for decimals, as on receipts and bank statements: S/ 3,121.47.
SYMBOLS={'PEN':'S/','USD':'US$','EUR':'€','GBP':'£','JPY':'¥','CNY':'CN¥','MXN':'MX$','BRL':'R$','CAD':'CA$','AUD':'A$','INR':'₹'}

def money(value,currency=''):
    """S/ 3,121.47; a currency without a symbol keeps its code after (1,200.00 CHF)."""
    places=0 if currency=='JPY' else 2
    amount=f'{round(value,places):,.{places}f}'
    symbol=SYMBOLS.get(currency)
    return symbol+' '+amount if symbol else (amount+' '+currency).strip()

def currency_intent(query):
    query=normal(query).strip()
    # The target may repeat an amount ("10pen to 10usd"); only its currency matters.
    target=r'(?:\s+(?:to|in|en|a)\s+(?:'+AMOUNT+r'\s*)?(.+))?'
    prefix=re.fullmatch(r'([$€£]|s/)\s*'+AMOUNT+target,query)
    if prefix:amount=parse_amount(prefix[2]);src=CURRENCIES[prefix[1]];dst=CURRENCIES.get(prefix[4] or '')
    else:
        # The space between amount and currency is optional: 100$, 50€, 100usd.
        m=re.fullmatch(AMOUNT+r'\s*(.+?)'+target,query)
        if not m:return None
        amount=parse_amount(m[1]);src=CURRENCIES.get(m[2]);dst=CURRENCIES.get(m[4] or '')
    # Without a target, convert to soles; soles themselves go to dollars.
    return (amount,src,dst or ('USD' if src=='PEN' else 'PEN')) if src else None

ZONES={'paris':'Europe/Paris','london':'Europe/London','londres':'Europe/London','lima':'America/Lima','madrid':'Europe/Madrid','tokyo':'Asia/Tokyo','tokio':'Asia/Tokyo','new york':'America/New_York','nueva york':'America/New_York','beijing':'Asia/Shanghai','pekin':'Asia/Shanghai','shanghai':'Asia/Shanghai','sydney':'Australia/Sydney','berlin':'Europe/Berlin','berlin':'Europe/Berlin','rome':'Europe/Rome','roma':'Europe/Rome','utc':'UTC','mexico':'America/Mexico_City','bogota':'America/Bogota','buenos aires':'America/Argentina/Buenos_Aires'}

class Answers:
    def __init__(self):self.cache={}
    def fetch(self,url,ttl=600,as_text=False):
        cached=self.cache.get(url)
        if cached and time.time()-cached[0]<ttl:return cached[1]
        request=Request(url,headers={'User-Agent':'QuickshellUniversalSearch/1.0','Accept':'text/html' if as_text else 'application/json'})
        with urlopen(request,timeout=5) as response:
            raw=response.read(2_000_001)
            if len(raw)>2_000_000:raise ValueError('Response too large')
            data=raw.decode('utf-8') if as_text else json.loads(raw)
        self.cache[url]=(time.time(),data);return data
    def place(self,name,lang):
        data=self.fetch('https://geocoding-api.open-meteo.com/v1/search?'+urlencode({'name':name,'count':1,'language':lang}),86400)
        return next(iter(data.get('results',[])),None)
    def define(self,language,word,build=everything):
        """Every sense of a word for the dictionary mode; `state` tells a missing word from a failure."""
        elsewhere=sites((language,),word)
        try:return dict(state='found',language=language,**self.definition(language,word,build))
        except DefinitionNotFound:return dict(state='missing',sites=elsewhere)
        except Exception:return dict(state='error',sites=elsewhere)
    def definition(self,language,word,build):
        result=dictionary_lookup(self.fetch,language,word,build)
        # Under the spelling that was found: «efímero» for «efimero».
        return {**result,'sites':sites((language,),result['word'])}
    def ask(self,asked,english,publish):
        """The answer to «banco?», looked up in its languages at once. It is published as soon as it
        is sure, and again if the other language has the word too."""
        languages,word=asked;lock=threading.Lock()
        results={code:dict(state='missing') for code in ('es','en') if code not in languages};sent=[]
        def look(language):
            result=self.define(language,word,card)
            with lock:
                results[language]=result
                chosen=best(results,'en' if english else 'es')
                if chosen is None or chosen in sent:return
                sent.append(chosen)
                if chosen['state']=='found':publish(chosen)
                # A question of several words is seldom for the dictionary.
                elif ' ' in word:return
                elif chosen['state']=='missing':publish({**self.not_found(word,english),'sites':sites(languages,word)})
                else:publish({**self.unavailable(english),'sites':sites(languages,word)})
        threads=[threading.Thread(target=look,args=(language,),daemon=True) for language in languages]
        for thread in threads:thread.start()
        return threads
    @staticmethod
    def not_found(word,english):
        return dict(title='No dictionary entry found' if english else 'No se encontró la palabra',subtitle=word,copy='',icon='dictionary',provider='')
    @staticmethod
    def unavailable(english):
        return dict(title='Online result unavailable' if english else 'Resultado en línea no disponible',subtitle='Try again or search the web' if english else 'Vuelve a intentarlo o busca en la web',copy='',icon='cloud_off',provider='')
    def answer(self,query,english=False,online=True):
        value=calculate(query)
        if value is not None:return dict(title=value,subtitle=query,copy=value,icon='calculate',provider='')
        value=convert(query)
        if value is not None:return dict(title=value,subtitle=query,copy=value,icon='straighten',provider='')
        intent=currency_intent(query)
        time_match=re.fullmatch(r'(?:time in|hora en|hora de)\s+(.+)',query.strip(),re.I)
        weather_match=re.fullmatch(r'(?:weather in|weather|clima en|tiempo en|clima)\s+(.+)',query.strip(),re.I)
        definition=dictionary_intent(query)
        try:
            if intent and online:
                amount,src,dst=intent
                rate=self.fetch(f'https://api.frankfurter.dev/v2/rate/{src}/{dst}',86400)
                result=amount*float(rate['rate'])
                value=money(result,dst)
                # The copy has no thousands commas, so it pastes into forms and calculators.
                return dict(title=value,subtitle=query,copy=money(result).replace(',','')+' '+dst,icon='currency_exchange',provider='Frankfurter · '+rate['date'])
            if time_match:
                name=time_match[1];zone=ZONES.get(normal(name),name if '/' in name else '')
                if not zone and online:
                    place=self.place(name,'en' if english else 'es');zone=place.get('timezone','') if place else ''
                if zone:
                    now=datetime.now(ZoneInfo(zone));value=now.strftime('%H:%M')
                    return dict(title=value,subtitle=name+' · '+zone,copy=value,icon='schedule',provider=now.strftime('%d/%m/%Y · UTC%z'))
            if weather_match and online:
                place=self.place(weather_match[1],'en' if english else 'es')
                if place:
                    weather=self.fetch('https://api.open-meteo.com/v1/forecast?'+urlencode({'latitude':place['latitude'],'longitude':place['longitude'],'current':'temperature_2m,weather_code','daily':'temperature_2m_max,temperature_2m_min','forecast_days':1,'timezone':'auto'}))
                    current=weather['current'];daily=weather['daily'];value=str(current['temperature_2m'])+' °C'
                    code=int(current['weather_code']);condition=('Clear' if english else 'Despejado') if code==0 else ('Cloudy' if english else 'Nublado') if code<=3 else ('Rain / snow' if english else 'Lluvia / nieve')
                    return dict(title=value+' · '+condition,subtitle=place['name']+', '+place.get('country_code','')+' · ↑ '+str(daily['temperature_2m_max'][0])+'° ↓ '+str(daily['temperature_2m_min'][0])+'°',copy=value,icon='partly_cloudy_day',provider='Open-Meteo · '+current['time'].replace('T',' '))
            if definition and online:
                return self.definition(*definition,card)
        except DefinitionNotFound:
            return {**self.not_found(definition[1],english),'sites':sites(definition[:1],definition[1])}
        except (OSError,ValueError,KeyError,IndexError,ZoneInfoNotFoundError):
            if intent or time_match or weather_match or definition:
                return {**self.unavailable(english),'sites':sites(definition[:1],definition[1]) if definition else []}
        return None
