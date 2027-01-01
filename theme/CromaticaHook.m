/* CromaticaHook.m: chain-safe method hooks; see CromaticaHook.h. */
#import "CromaticaHook.h"

BOOL CromaticaHooksLive = NO;

static BOOL
croOwns(Class c, SEL s)
{
  unsigned n, i;
  Method *ml = class_copyMethodList(c, &n);
  BOOL own = NO;

  for (i = 0; i < n && !own; i++)
    own = sel_isEqual(method_getName(ml[i]), s);
  free(ml);
  return own;
}

IMP
CroHookStock(CroHook *h)
{
  if (h->added)
    {
      Class c = objc_getClass(h->cls);

      return class_getMethodImplementation(class_getSuperclass(c), sel_registerName(h->sel));
    }
  return *h->stock;
}

void
CroHookSet(CroHook *h, BOOL on)
{
  Class c = objc_getClass(h->cls);
  SEL s;
  Method m;
  IMP cur;

  if (c == Nil)
    return;
  s = sel_registerName(h->sel);
  m = class_getInstanceMethod(c, s);
  if (m == NULL)
    return;
  cur = method_getImplementation(m);
  if (h->installed && cur == CroHookStock(h) && cur != h->mine)
    h->installed = NO;   /* another part put back what ours replaced: ours left the chain */
  if (on && !h->installed)
    {
      if (h->addIfInherited && !h->added && !croOwns(c, s)
          && class_addMethod(c, s, h->mine, method_getTypeEncoding(m)))
        {
          h->added = YES;
          *h->stock = class_getMethodImplementation(class_getSuperclass(c), s);
        }
      else
        {
          IMP prev = method_setImplementation(m, h->mine);

          if (prev != h->mine)
            *h->stock = prev;
        }
      h->installed = YES;
    }
  else if (!on && h->installed && !h->added && cur == h->mine)
    {
      method_setImplementation(m, *h->stock);
      h->installed = NO;
    }
  /* off otherwise: another part wrapped ours, or ours was added; it stays
     in the chain and passes through (CRO_PASS) */
}
