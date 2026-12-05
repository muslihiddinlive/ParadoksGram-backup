# ParadoksGram-backup

Avtomatik tarix zaxirasi. Bu yerda kod fayllari ko'rinmaydi: hammasi maxsus `refs`larda saqlanadi.

Saqlanadigan repolar: ParadoksGram, ParadoksGram-Windows, ParadoksGram-linux (hammasi public).
Private reponi bu yerga qo'shmang: bu repo public.

- `refs/keep/<repo>/<sha>`: har bir branch/tag uchi uchun alohida ref. Ref borligi uchun commit hech qachon
  o'chmaydi, upstream'da force-push qilinsa yoki branch o'chirilsa ham.
- `refs/mirror/<repo>/heads/*` va `.../tags/*`: branch va tag'lar oxirgi marta qayerda turgani.

Qachon ishlaydi: push bo'lishi bilan (BuildNoticer signal beradi), har 6 soatda va qo'lda (Actions -> Backup -> Run workflow).

## Tiklash

```
git fetch https://github.com/muslihiddinlive/ParadoksGram-backup \
  refs/keep/paradoksgram/<sha>:refs/heads/tiklangan
```

`<sha>` ni topish: `git ls-remote https://github.com/muslihiddinlive/ParadoksGram-backup 'refs/keep/paradoksgram/*'`.

Eslatma: submodule'lar (boshqalarning kutubxonalari) bu yerga ko'chirilmaydi, faqat repolarning o'z tarixi.
