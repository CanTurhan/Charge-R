import {test,before,after,beforeEach} from 'node:test';
import assert from 'node:assert/strict';
import fs from 'node:fs';
import {initializeTestEnvironment,assertSucceeds,assertFails} from '@firebase/rules-unit-testing';
import {doc,setDoc,getDoc,deleteDoc,collection,collectionGroup,getDocs,query,where,serverTimestamp} from 'firebase/firestore';
let env;
const data=(uid,text='Good coffee and helpful staff.')=>({authorId:uid,displayName:'Reviewer',rating:4,
  text,status:'published',moderationVersion:1,createdAt:serverTimestamp(),updatedAt:serverTimestamp()});
const review=(db,uid='alice',place='ocm_1')=>doc(db,`places/${place}/reviews/${uid}`);
const auth=(uid,verified=true)=>env.authenticatedContext(uid,{email_verified:verified}).firestore();
before(async()=>{env=await initializeTestEnvironment({projectId:'demo-charge-r',firestore:{
  host:'127.0.0.1',port:8180,rules:fs.readFileSync(new URL('../../firestore.rules',import.meta.url),'utf8')}});});
after(async()=>{await env?.cleanup();});
beforeEach(async()=>{await env.clearFirestore();});
test('verified member can publish respectful Turkish/English feedback',async()=>{
  for(const [i,text] of ['Çok güzel kahve, çalışanlar nazikti.','Service was slow and the charger did not work.',
    'A picnic area near Scunthorpe. Great pictures!','Şık bir yer, sık sık geliyorum.','Nice coffee 👍'].entries()) {
    const db=auth(`user${i}`); await assertSucceeds(setDoc(review(db,`user${i}`),data(`user${i}`,text)));
  }
});
test('server rejects direct writes containing TR/EN insults and obfuscation',async()=>{
  for(const [i,text] of ['Sen aptalsın.','Gerizekâlısınız','İDİOT','you are an idiot','f.u.c.k','s a l a k',
    'sh1t','f\u200Buck','i\u0307diot','First line\nYou idiot\nNext line'].entries()) {
    const db=auth(`user${i}`);
    await assertFails(setDoc(review(db,`user${i}`),data(`user${i}`,text)));
  }
  const db=env.unauthenticatedContext().firestore();
  assert.equal((await getDocs(query(collection(db,'places/ocm_1/reviews'),where('status','==','published')))).size,0);
});
test('client cannot forge filter success, author, rating or verification',async()=>{
  const db=auth('alice');
  await assertFails(setDoc(review(db,'bob'),data('bob')));
  await assertFails(setDoc(review(db),{...data('alice'),filterPassed:true}));
  await assertFails(setDoc(review(db),{...data('alice'),rating:6}));
  await assertFails(setDoc(review(db),{...data('alice'),rating:4.5}));
  await assertFails(setDoc(review(auth('new',false),'new'),data('new')));
  await assertFails(setDoc(review(env.unauthenticatedContext().firestore()),data('alice')));
});
test('offensive update leaves the existing published review intact',async()=>{
  const db=auth('alice'); await assertSucceeds(setDoc(review(db),data('alice')));
  const before=(await getDoc(review(db))).data();
  await assertFails(setDoc(review(db),{...before,text:'You idiot',updatedAt:serverTimestamp()}));
  assert.equal((await getDoc(review(db))).data().text,before.text);
});
test('one review per account/place can be edited or deleted only by its author',async()=>{
  const db=auth('alice'); await assertSucceeds(setDoc(review(db),data('alice')));
  const saved=(await getDoc(review(db))).data();
  await assertSucceeds(setDoc(review(db),{...saved,rating:5,text:'Excellent coffee.',updatedAt:serverTimestamp()}));
  await assertFails(deleteDoc(review(auth('bob'))));
  await assertSucceeds(deleteDoc(review(db)));
});
test('display names also pass through the server filter',async()=>{
  const db=auth('alice'); await assertFails(setDoc(review(db),{...data('alice'),displayName:'You idiot'}));
});
test('vehicle profiles are private, typed, and cannot be written for another member',async()=>{
  const db=auth('alice'); const ref=doc(db,'users/alice');
  const vehicle={brand:'A',model:'EV',version:'60',year:2025,mileageKm:10000};
  await assertSucceeds(setDoc(ref,{vehicle}));
  await assertFails(getDoc(doc(auth('bob'),'users/alice')));
  await assertFails(setDoc(doc(auth('bob'),'users/alice'),{vehicle}));
  await assertFails(setDoc(ref,{vehicle:{...vehicle,mileageKm:-1}}));
  await assertFails(setDoc(ref,{vehicle,moderator:true}));
});
test('report and block records are private and cannot alter public reviews',async()=>{
  const alice=auth('alice'),bob=auth('bob');
  await setDoc(review(alice),data('alice'));
  await assertSucceeds(setDoc(doc(bob,'users/bob/reports/ocm_1_alice'),{
    placeId:'ocm_1',authorId:'alice',reason:'offensive',createdAt:serverTimestamp()}));
  await assertSucceeds(setDoc(doc(bob,'users/bob/blocks/alice'),{displayName:'Reviewer',createdAt:serverTimestamp()}));
  await assertFails(getDoc(doc(alice,'users/bob/reports/ocm_1_alice')));
  await assertFails(deleteDoc(review(bob)));
  await assertSucceeds(deleteDoc(doc(bob,'users/bob/blocks/alice')));
});
test('a banned account cannot publish another clean-looking review',async()=>{
  await env.withSecurityRulesDisabled(async(context)=>{
    await setDoc(doc(context.firestore(),'moderationBans/alice'),{reason:'abuse'});
  });
  await assertFails(setDoc(review(auth('alice')),data('alice')));
});
test('account deletion can find only its own published reviews across places',async()=>{
  const alice=auth('alice'),bob=auth('bob');
  await setDoc(review(alice,'alice','ocm_1'),data('alice'));
  await setDoc(review(alice,'alice','geo_test'),data('alice'));
  await setDoc(review(bob,'bob','ocm_1'),data('bob'));
  const own=query(collectionGroup(alice,'reviews'),where('authorId','==','alice'),where('status','==','published'));
  const found=await assertSucceeds(getDocs(own));
  assert.equal(found.size,2);
  await assertFails(getDocs(query(collectionGroup(alice,'reviews'),where('authorId','==','bob'),where('status','==','published'))));
  for(const saved of found.docs) await assertSucceeds(deleteDoc(saved.ref));
  assert.equal((await getDoc(review(bob,'bob','ocm_1'))).exists(),true);
});
