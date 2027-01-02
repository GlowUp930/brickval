import assert from "node:assert/strict";
// Runs actual backend modules with controlled auth/database/provider boundaries.
// No live backend, provider, account, or subscription writes are made.
// Regression assertions cover local boundaries; they do not prove live integrations.
import { build } from 'esbuild';
import { createRequire } from 'node:module';
import { mkdtemp, rm } from 'node:fs/promises';
import { tmpdir } from 'node:os';
import { join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const root = fileURLToPath(new URL('../', import.meta.url));
const temp = await mkdtemp(join(tmpdir(), 'bv-audit-backend-'));
const require = createRequire(import.meta.url);
const originalFetch = globalThis.fetch;
globalThis.fetch = () => { throw new Error('Unexpected outbound network request in audit'); };
globalThis.bvAudit = {};
const next = `export const NextRequest = Request; export class NextResponse extends Response { static json(data, init) { return new NextResponse(JSON.stringify(data), init); } }`;
const signedIn = `export async function signedInUserID() { return globalThis.bvAudit.userId; }`;
const db = `export const supabase = new Proxy({}, { get(_, key) { return globalThis.bvAudit.db[key]; } });`;
let serial = 0;
async function load(path, mocks = {}) {
  const outfile = join(temp, `${serial++}.cjs`);
  const replacements = {'next/server': next, './supabase': db, '@/lib/supabase': db, ...mocks};
  await build({entryPoints:[resolve(root,path)], outfile, bundle:true, platform:'node', format:'cjs',
    packages:'external', tsconfig:resolve(root,'tsconfig.json'), logLevel:'silent',
    plugins:[{name:'audit-boundaries', setup(builder) {
      builder.onResolve({filter:/.*/}, args => Object.hasOwn(replacements,args.path) ? {path:args.path, namespace:'audit'} : undefined);
      builder.onLoad({filter:/.*/,namespace:'audit'}, args => ({contents:replacements[args.path],loader:'js'}));
    }}]});
  return require(outfile);
}
const request = body => new Request('http://localhost/audit', {method:'POST',headers:{'content-type':'application/json'},body:JSON.stringify(body)});
let checks = 0;
function check(actual, expected) { assert.deepEqual(actual, expected); checks++; }
try {
  process.env.REVENUECAT_WEBHOOK_SECRET = 'audit-local-only';
  process.env.BRICKVALUE_NOTIFICATIONS_ENABLED = 'false';
  let pro = true, version = 0, current = true;
  globalThis.bvAudit.current = () => current;
  globalThis.bvAudit.db = {async rpc(name, args) {
    if (args.p_version_ms > version) { pro=args.p_active; version=args.p_version_ms; }
    return {data:true,error:null};
  }};
  const rc = await load('src/app/api/webhook/revenuecat/route.ts', {
    '@/lib/revenuecat-entitlement': `export async function fetchRevenueCatProEntitlement(){return globalThis.bvAudit.current();}`,
    '@/lib/apns': `export async function sendAPNsAlert(){throw new Error('Unexpected notification');}`,
  });
  async function webhook(type, timestamp) {
    const req=request({event:{id:`event-${type}`,type,app_user_id:'audit-user',entitlement_ids:['pro'],event_timestamp_ms:timestamp}});
    req.headers.set('authorization','Bearer audit-local-only');
    return (await rc.POST(req)).status;
  }
  check(await webhook('PRODUCT_CHANGE',200),200); check(pro,true);
  check(await webhook('BILLING_ISSUE',201),200); check(pro,true);
  current=false; check(await webhook('EXPIRATION',300),200); check(pro,false);
  current=true; await webhook('RENEWAL',100); check(pro,false);
  current=null; check(await webhook('RENEWAL',400),503); check(pro,false);

  process.env.STRIPE_WEBHOOK_SECRET='audit-local-only';
  globalThis.bvAudit.db={async rpc(){return {error:{message:'simulated outage'}};}};
  const stripe = await load('src/app/api/webhook/route.ts', {
    '@/lib/stripe': `export const stripe={webhooks:{constructEvent(){return {id:'evt',created:1,type:'customer.subscription.updated',data:{object:{id:'sub'}}};}},subscriptions:{async retrieve(){return {id:'sub',status:'active',customer:'cus',metadata:{clerk_user_id:'audit-user'}};}}};`,
  });
  const sr=request({}); sr.headers.set('stripe-signature','test');
  check((await stripe.POST(sr)).status,500);

  const pricing=await load('src/lib/compute-pricing.ts');
  const ebay={new_sales:[{price_usd:100}],used_sales:[{price_usd:80}],data_source:'listing'};
  const e=pricing.computePricing(ebay,null,'12345',false).pricing;
  check(e.hero_new_avg_usd,100); check(e.hero_used_avg_usd,80);check(e.new_data_source,'listing');
  const b=pricing.computePricing(ebay,{sold_new:{avg_price:'90'}},'12345',false).pricing;
  check(b.data_source,'sold');check(b.used_data_source,'listing');

  const scanAccess=await load('src/lib/scan-request-access.ts',{
    './signed-in-user':signedIn,
    './revenuecat-entitlement':`export async function fetchRevenueCatProEntitlement(){return globalThis.bvAudit.reconciled===true;}`,
    './apple-purchase':`export function verifiedSubscriptionID(value){return value==='signed-by-apple' ? '2000000123456789' : null;}`,
  });
  process.env.BRICKVALUE_RECOVERY_SECRET='audit-only';
  process.env.NODE_ENV='test'; delete process.env.VERCEL;
  globalThis.bvAudit.userId=null;
  let budget=true, unavailable=false, paid=false;
  globalThis.bvAudit.db={async rpc(name){
    if (name==='authorize_pro_request') return {error:{code:'PGRST202'}};
    return unavailable ? {error:'outage'} : {data:budget};
  },from(table){return {async upsert(){return {error:null};},select(){const q={eq(){return q;},gt(){return q;},in(){return Promise.resolve({data:[]});},async maybeSingle(){return {data:table==='users' ? {is_pro:paid} : null};}};return q;}};}};
  const guest=await scanAccess.scanRequestAccess(request({}));
  check(guest.status,402);
  check((await guest.json()).error,'paywall');
  check((await scanAccess.scanRequestAccess(request({}), 'history')).status,402);
  globalThis.bvAudit.userId='audit-user';
  paid=true;
  check((await scanAccess.scanRequestAccess(request({}))).userId,'audit-user');
  budget=false; check((await scanAccess.scanRequestAccess(request({}))).status,429);
  unavailable=true; check((await scanAccess.scanRequestAccess(request({}))).status,503);
  globalThis.bvAudit.userId=null;
  const expired=request({});expired.headers.set('authorization','Bearer expired');
  check((await scanAccess.scanRequestAccess(expired)).status,401);

  // Reading collection history has its own request budget and never touches scan-credit RPCs.
  budget=true; unavailable=false; globalThis.bvAudit.userId='audit-user';
  const historyCalls=[];
  globalThis.bvAudit.db.rpc=async (name, args)=>{historyCalls.push({name,args});return {data:'allowed'};};
  check((await scanAccess.scanRequestAccess(request({}), 'history')).userId,'audit-user');
  check(historyCalls.length,1);
  check(historyCalls[0].name,'authorize_pro_request');
  check(historyCalls[0].args,{p_scope:'history',p_user_id:'audit-user'});
  check((await scanAccess.scanRequestAccess(new Request('http://localhost/identify-region'))).userId,'audit-user');
  check(historyCalls[1].args.p_scope,'regions');
  check((await scanAccess.scanRequestAccess(request({}))).userId,'audit-user');
  check(historyCalls[2].args.p_scope,'primary');
  let rpcCount=0;
  for (const [outcome,http] of [['deleting',503],['limited',429],['bad-response',503],[null,503]]) {
    globalThis.bvAudit.db.rpc=async ()=>{rpcCount++; return outcome ? {data:outcome} : {error:{code:'timeout'}};};
    check((await scanAccess.scanRequestAccess(request({}))).status,http);
  }
  check(rpcCount,4);
  paid=false;
  const recoveryCalls=[];
  globalThis.bvAudit.db.rpc=async name=>{
    recoveryCalls.push(name);
    if(name==='apply_subscription_entitlement') paid=true;
    return {data:paid ? 'allowed' : 'inactive'};
  };
  check((await scanAccess.scanRequestAccess(request({}))).status,402);
  globalThis.bvAudit.reconciled=true;
  check((await scanAccess.scanRequestAccess(request({}))).userId,'audit-user');
  check(recoveryCalls,['authorize_pro_request','authorize_pro_request','apply_subscription_entitlement','authorize_pro_request']);
  globalThis.bvAudit.userId=null;
  check((await scanAccess.scanRequestAccess(expired, 'history')).status,401);

  // Buying Pro is enough: Apple's signed purchase works without an account.
  globalThis.bvAudit.reconciled=false; paid=false;
  const buyer=request({}); buyer.headers.set('authorization','StoreKit signed-by-apple');
  const purchaseCalls=[];
  globalThis.bvAudit.db.rpc=async (name,args)=>{
    purchaseCalls.push([name,args.p_user_id]);
    if(name==='apply_subscription_entitlement') paid=true;
    return {data:paid ? 'allowed' : 'inactive'};
  };
  check((await scanAccess.scanRequestAccess(buyer)).userId,'apple:2000000123456789');
  check(purchaseCalls,['authorize_pro_request','apply_subscription_entitlement','authorize_pro_request'].map(name=>[name,'apple:2000000123456789']));
  check((await scanAccess.scanRequestAccess(buyer,'history')).userId,'apple:2000000123456789');
  check(purchaseCalls.length,4);
  // Each purchase has its own request budget, like an account.
  globalThis.bvAudit.db.rpc=async ()=>({data:'limited'});
  check((await scanAccess.scanRequestAccess(buyer)).status,429);
  // A purchase the server cannot verify asks for sign-in and never reaches the database.
  globalThis.bvAudit.db.rpc=async ()=>{throw new Error('Unexpected database call');};
  for (const value of ['StoreKit forged','StoreKit','Basic signed-by-apple','signed-by-apple']) {
    const refused=request({}); refused.headers.set('authorization',value);
    check((await scanAccess.scanRequestAccess(refused)).status,401);
  }
  // The live server still has access rules version 6, which also let free users scan. A purchase counts as Pro there too.
  const olderRules=await load('src/lib/scan-request-access.ts',{
    './signed-in-user':signedIn,
    './revenuecat-entitlement':`export async function fetchRevenueCatProEntitlement(){return false;}`,
    './apple-purchase':`export function verifiedSubscriptionID(value){return value==='signed-by-apple' ? '2000000123456789' : null;}`,
    './monetization-policy':`export function getMonetizationPolicy(){return {version:6,gates:{},limits:{singleScansPerDay:3,introductoryBulkScans:1}};}`,
  });
  paid=false;
  const olderCalls=[];
  globalThis.bvAudit.db.rpc=async (name,args)=>{
    olderCalls.push([name,args.p_limit]);
    if(name==='apply_subscription_entitlement') paid=true;
    return {data:true};
  };
  for (let visit=0; visit<2; visit++) check((await olderRules.scanRequestAccess(buyer)).userId,'apple:2000000123456789');
  check(olderCalls,[['apply_subscription_entitlement',undefined],['consume_service_rate_limit',120],['consume_service_rate_limit',120]]);
  // A signed-in account always wins over a purchase.
  globalThis.bvAudit.userId='audit-user';
  globalThis.bvAudit.db.rpc=async (_,args)=>({data:args.p_user_id==='audit-user' ? 'allowed' : 'deleting'});
  check((await scanAccess.scanRequestAccess(buyer)).userId,'audit-user');
  globalThis.bvAudit.userId=null;

  let historyFetches=0;
  globalThis.bvAudit.historyCache={identifier:'21367',item_type:'set',new_sales:[{date:'2026-09-01T00:00:00Z',price_usd:12,quantity:2}],used_sales:[],fetched_at:new Date().toISOString(),new_error:null,used_error:null};
  globalThis.bvAudit.historyProvider=()=>{historyFetches++;throw new Error('Cache should avoid upstream');};
  const historyRoute=await load('src/app/api/mobile/collection-history/route.ts', {
    '@/lib/scan-request-access':`export async function scanRequestAccess(){return {userId:'audit-user'};}`,
    '@/lib/cache':`export async function getCached(){return globalThis.bvAudit.historyCache;} export async function setCached(){}`,
    '@/lib/bricklink':`export async function fetchCollectionMarketGuides(){return globalThis.bvAudit.historyProvider();}`,
  });
  const historyResponse=await historyRoute.POST(request({items:[{identifier:'21367-1',item_type:'set'}]}));
  check(historyResponse.status,200);
  check((await historyResponse.json()).items[0].new_sales.length,1);
  check(historyFetches,0);
  check((await historyRoute.POST(request({items:Array(21).fill({identifier:'21367',item_type:'set'})}))).status,400);
  // A condition with no sold rows uses active listing rows and marks them as asking data.
  globalThis.bvAudit.historyCache=null;
  globalThis.bvAudit.historyProvider=()=>({
    sold_new:null, sold_used:null, stock_new:null,
    stock_used:{currency_code:'USD', price_detail:[{unit_price:'18',quantity:2}]},
  });
  const listingResponse=await historyRoute.POST(request({items:[{identifier:'21367',item_type:'set'}]}));
  check((await listingResponse.json()).items[0].used_sales[0].source,'listing');
  globalThis.bvAudit.historyProvider=()=>({
    sold_new:{currency_code:'USD',avg_price:'20',qty_avg_price:'15'},
    stock_new:{currency_code:'EUR',avg_price:'500',qty_avg_price:'600'},
    sold_used:{currency_code:'USD',avg_price:'0',qty_avg_price:'0'},
    stock_used:{currency_code:'USD',avg_price:'13',qty_avg_price:'11'},
  });
  const quotes=await historyRoute.POST(request({items:[
    {identifier:'21367',item_type:'set'}, {identifier:'sh0133',item_type:'minifig'},
  ]}));
  const [setQuote,figureQuote]=(await quotes.json()).items;
  check(setQuote.pricing,{new_sold_avg_usd:20,new_stock_avg_usd:null,used_sold_avg_usd:null,used_stock_avg_usd:13});
  check(figureQuote.pricing,{new_sold_avg_usd:15,new_stock_avg_usd:null,used_sold_avg_usd:null,used_stock_avg_usd:11});
  globalThis.bvAudit.historyProvider=()=>({
    sold_used:null, stock_used:{currency_code:'USD',qty_avg_price:'100'},
  });
  const partial=await historyRoute.POST(request({items:[{identifier:'sh0133',item_type:'minifig'}]}));
  check((await partial.json()).items[0].pricing.used_stock_avg_usd,null);

  const region=await load('src/app/api/minifig/bulk-scan/identify-region/route.ts',{
    '@/lib/scan-request-access':`export async function scanRequestAccess(){return {userId:'audit-user'};}`,
    '@/lib/backend-error-reporting':`export async function reportBulkScanError(){}`,
    '@/lib/bulk-scan-session':`export function verifyBulkScanSession(){return {expiresAt:9999999999,scanSource:'camera',regionIds:['r1']};}`,
    '@/lib/brickognize':`export class BrickognizeUnavailableError extends Error{}; export async function identifyNonSet(){return {detections:[{id:'fig1',score:0.99,item_type:'minifig'}]};}`,
    '@/lib/bulk-minifig-lookup':`export async function lookupBulkMinifigures(){return [{figNumber:'fig1',result:{name:'figure',pricing:{hero_new_avg_usd:12}}}];}`,
    '@/lib/scan-gate':`export async function authorizeBulkScan(){globalThis.bvAudit.decisions++;return {allowed:false,usage:{}};} export async function consumeFeatureUsage(){throw new Error('Non-idempotent charging');}`,
  });
  globalThis.bvAudit.decisions=0;globalThis.bvAudit.db={async rpc(){return {data:true};}};
  function crop(){const f=new FormData();f.set('image',new Blob(['test'],{type:'image/jpeg'}),'crop.jpg');f.set('regionId','r1');f.set('sessionToken','signed-fixture');return new Request('http://localhost/identify-region',{method:'POST',body:f});}
  check((await region.POST(crop())).status,402);check((await region.POST(crop())).status,402);check(globalThis.bvAudit.decisions,2);
  const rankedRegion=await load('src/app/api/minifig/bulk-scan/identify-region/route.ts',{
    '@/lib/scan-request-access':`export async function scanRequestAccess(){return {userId:'audit-user'};}`,
    '@/lib/backend-error-reporting':`export async function reportBulkScanError(){}`,
    '@/lib/bulk-scan-session':`export function verifyBulkScanSession(){return {expiresAt:9999999999,scanSource:'camera',regionIds:['r1']};}`,
    '@/lib/brickognize':`export class BrickognizeUnavailableError extends Error{}; export async function identifyNonSet(){return {detections:[globalThis.bvAudit.detection]};}`,
    '@/lib/bulk-minifig-lookup':`export async function lookupBulkMinifigures([id]){
      globalThis.bvAudit.lookups.push(id);
      if (id === 'fig1') return [{figNumber:id,error:'not_found'}];
      return [{figNumber:id,result:{figInfo:{fig_number:id},pricing:{used_sold_avg_usd:12}}}];
    }`,
    '@/lib/scan-gate':`export async function authorizeBulkScan(){return {allowed:true,usage:{}};}`,
  });
  globalThis.bvAudit.lookups=[];
  globalThis.bvAudit.detection={id:'fig1',item_type:'minifig',score:0.94,alternatives:[{id:'fig2',score:0.71},{id:'FIG1',score:0.85}]};
  const regionResponse=await rankedRegion.POST(crop());
  const ranked=await regionResponse.json();
  check(regionResponse.headers.get('server-timing'),
    'total;dur='+ranked.timings.total_ms+', recognition;dur='+ranked.timings.identification_ms+', pricing;dur='+ranked.timings.pricing_ms);
  check(ranked.timings.total_ms >= ranked.timings.identification_ms && ranked.timings.total_ms >= ranked.timings.pricing_ms,true);
  check(ranked.status,'matched');
  check(ranked.candidates.map(c=>c.id),['fig1','fig2']);
  check(ranked.candidates[0].result.pricing_resolution,'identity_only');
  check(ranked.candidates[1].result.pricing.used_sold_avg_usd,12);
  globalThis.bvAudit.detection.alternatives[0].score=0.90;
  globalThis.bvAudit.lookups=[];
  const reviewForm=await crop().formData();
  reviewForm.set('priceAlternatives','on_review');
  const review=await (await rankedRegion.POST(new Request('http://localhost/identify-region',{method:'POST',body:reviewForm}))).json();
  check(review.status,'review');
  check(review.candidates.map(c=>c.id),['fig1','fig2']);
  check(globalThis.bvAudit.lookups,['fig1']);
  const sharedPricing=await load('src/lib/bulk-minifig-lookup.ts',{
    './minifig-market-snapshots':`export async function resolveMinifigMarketSnapshot(id) {
      globalThis.bvAudit.lookups.push(id);
      await Promise.resolve();
      return {payload:{figInfo:{fig_number:id}}};
    }`,
  });
  globalThis.bvAudit.lookups=[];
  const prices=await Promise.all(['fig1','FIG1','fig2'].map(id=>sharedPricing.lookupBulkMinifigures([id])));
  check(globalThis.bvAudit.lookups,['fig1','fig2']);
  check(prices.map(([row])=>row.figNumber),['fig1','fig1','fig2']);
  await sharedPricing.lookupBulkMinifigures(['fig1']);
  check(globalThis.bvAudit.lookups,['fig1','fig2','fig1']);
  const single=await load('src/app/api/minifig/scan/route.ts',{
    'next/server':next+'; export function after(){}',
    '@/lib/scan-request-access':`export async function scanRequestAccess(){return {userId:'audit-user'};}`,
    '@/lib/backend-error-reporting':`export async function reportMinifigPricingOutcome(){}`,
    '@/lib/brickognize':`export class BrickognizeUnavailableError extends Error{};
      export async function identifyNonSet(_,options) {
        if (!options.throwOnFailure) return {detections:[]};
        const error = new BrickognizeUnavailableError();
        error.throttled = globalThis.bvAudit.throttled;
        throw error;
      }`,
    '@/lib/minifig-market-snapshots':`export async function resolveMinifigMarketSnapshot(){throw new Error('Unexpected price lookup');}`,
    '@/lib/scan-gate':`export async function checkFeatureAccess(){throw new Error('Duplicate check');}
      export async function consumeFeatureUsage(){throw new Error('Cannot charge a failed request');}`,
  });
  check((await single.POST(crop())).status,503);
  globalThis.bvAudit.throttled=true;
  check((await single.POST(crop())).status,429);
  const gate=await load('src/lib/scan-gate.ts', {
    './revenuecat-entitlement':`export async function fetchRevenueCatProEntitlement(){return globalThis.bvAudit.paid;}`,
  });
  let forbiddenCalls=0;
  globalThis.bvAudit.paid=false;
  globalThis.bvAudit.db={
    from(table){
      if(table!=='users' && table!=='user_feature_usage') {forbiddenCalls++; throw new Error('Free credit or session bypass');}
      const query={select(){return query;},eq(){return query;},
        async maybeSingle(){return {data:{is_pro:false,bulk_intro_grandfathered:true}};},
        async in(){return {data:[{feature:'bulk_scan',period_key:'lifetime',uses:0}]};}};
      return query;
    },
    async rpc(name){if(name!=='apply_subscription_entitlement'){forbiddenCalls++;throw new Error('Unexpected credit consumption');}return {data:true};},
  };
  check((await gate.checkFeatureAccess('audit-user','single_scan')).allowed,false);
  check((await gate.consumeFeatureUsage('audit-user','bulk_scan')).allowed,false);
  check((await gate.authorizeBulkScan('audit-user','old-free-session',9999999999)).allowed,false);
  check(forbiddenCalls,0);
  globalThis.bvAudit.paid=true;
  check((await gate.checkFeatureAccess('audit-user','single_scan')).allowed,true);
  check((await gate.authorizeBulkScan('audit-user','paid-session',9999999999)).allowed,true);
  globalThis.bvAudit.db={from(){return {select(){throw new Error('simulated outage');}};}};
  await assert.rejects(gate.consumeFeatureUsage('audit-user','bulk_scan'));checks++;

  const cache=await load('src/lib/cache.ts');let warnings=0;const warn=console.warn;
  console.warn=()=>warnings++;
  globalThis.bvAudit.db={from(){return {delete(){return {async lt(){return {error:{code:'outage'}};}};},async upsert(){return {error:{code:'outage'}};}};}};
  try {await cache.setCached('test',{});} finally {console.warn=warn;}
  check(warnings>0,true);
  const referrals=await load('src/lib/referrals.ts');let created=null;
  globalThis.bvAudit.db={from(table){if(table==='account_deletion_requests'){const q={select(){return q;},eq(){return q;},gt(){return q;},async maybeSingle(){return {data:null};}};return q;} return table==='users' ? {async upsert(){return {error:null};}} : {
    select(){const captured=created;const query={eq(){return query;},async maybeSingle(){return {data:captured ? {code:captured} : null};}};return query;},
    async insert(row){if(created)return {error:{code:'23505'}};created=row.code;return {error:null};},
  };}};
  const codes=await Promise.all([referrals.getOrCreateReferralCode('owner'),referrals.getOrCreateReferralCode('owner')]);check(codes[0],codes[1]);
  const deletion=await load('src/app/api/delete-account/route.ts', {
    '@/lib/signed-in-user': signedIn,
    '@/lib/auth': `export async function deleteBetterAuthUser(){} export async function linkedAccounts(){return [];}`,
    '@/lib/apple-permission': `export async function cancelApplePermission(){}`,
    '@clerk/nextjs/server': `export async function clerkClient(){return {users:{async deleteUser(){if(globalThis.bvAudit.deletionFails)throw new Error('provider outage');}}};}`,
    '@/lib/supabase': `export function getSupabase(){return globalThis.bvAudit.db;}`,
  });
  globalThis.bvAudit.userId='audit-user';
  globalThis.bvAudit.db={async rpc(){return {error:null};},from(){return {update(){return {async eq(){return {error:{message:'receipt unavailable'}};}};}};}};
  check((await deletion.POST(new Request('https://brickvalue.live/api/delete-account',{method:'POST'}))).status,200);
  globalThis.bvAudit.deletionFails=true;
  check((await deletion.POST(new Request('https://brickvalue.live/api/delete-account',{method:'POST'}))).status,503);

  // A slow retail-price provider must not hold up the reply. The incomplete
  // answer is kept only briefly, and the late price is saved for the next lookup.
  const lookup=await load('src/app/api/lookup/route.ts',{
    'next/server':next+'; export function after(task){globalThis.bvAudit.tasks.push(task);}',
    '@/lib/scan-request-access':`export async function scanRequestAccess(){return {userId:'audit-user'};}`,
    '@/lib/backend-error-reporting':'export function reportMinifigPricingOutcome(){}',
    '@/lib/ebay':`export async function getEbayMarketData(){return {new_sales:[],used_sales:[],data_source:'listing'};}`,
    '@/lib/bricklink':`export async function getBrickLinkMarketData(){return {sold_new:{avg_price:'90'}};} export async function getPartMarketData(){} export async function getBrickLinkColors(){return [];}`,
    '@/lib/frankfurter':'export async function getExchangeRates(){return null;}',
  });
  process.env.BRICKSET_API_KEY='audit-local-only';
  const rows=new Map();
  globalThis.bvAudit.db={from(){return {
    select(){let key;const q={eq(_,value){key=value;return q;},gt(){return q;},async single(){return {data:rows.get(key)??null,error:null};}};return q;},
    delete(){return {async lt(){return {error:null};}};},
    async upsert(row){rows.set(row.cache_key,row);return {error:null};},
  };}};
  globalThis.fetch=async()=>{await new Promise(done=>setTimeout(done,3000));return Response.json({sets:[{LEGOCom:{US:{retailPrice:50}}}]});};
  const lookupSet=async()=>{
    globalThis.bvAudit.tasks=[];
    const payload=await (await lookup.POST(request({setNumber:'12345'}))).json();
    await Promise.all(globalThis.bvAudit.tasks.map(task=>typeof task==='function' ? task() : task));
    return payload.pricing;
  };
  const hoursKept=()=>(Date.parse(rows.get('lookup:v2:set:12345').expires_at)-Date.now())/3600000;
  const slow=await lookupSet();
  check(slow.hero_new_avg_usd,90);check(slow.rrp_usd,null);check(hoursKept()<1,true);
  check(rows.get('brickset_rrp:12345').data,{rrp_usd:50});
  rows.delete('lookup:v2:set:12345');
  check((await lookupSet()).rrp_usd,50);check(hoursKept()>23,true);
  console.log(`${checks} reliability backend assertions passed.`);
} finally {
  globalThis.fetch=originalFetch;delete globalThis.bvAudit;
  await rm(temp,{recursive:true,force:true});
}
