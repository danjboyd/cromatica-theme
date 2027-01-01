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
      BOOL own = croOwns(c, s);

      if (!own && !h->addIfInherited)
        {
          /* replacing it would change the superclass's method for every
             class under it: skip the hook (another GNUstep version) */
          if (!h->refused)
            NSLog(@"Cromatica: -[%s %s] is inherited here; hook skipped", h->cls, h->sel);
          h->refused = YES;
          return;
        }
      if (!own && !h->added)
        {
          /* the original is set before ours can be reached */
          *h->stock = class_getMethodImplementation(class_getSuperclass(c), s);
          h->added = YES;
          if (class_addMethod(c, s, h->mine, method_getTypeEncoding(m)))
            {
              h->installed = YES;
              return;
            }
          h->added = NO;
        }
      if (cur != h->mine)
        *h->stock = cur;   /* saved before ours is installed (another thread may call it) */
      cur = method_setImplementation(m, h->mine);
      if (cur != h->mine && cur != *h->stock)
        *h->stock = cur;   /* changed in between: keep what was really replaced */
      h->installed = YES;
    }
  else if (!on && h->installed && !h->added && cur == h->mine)
    {
      method_setImplementation(m, *h->stock);
      h->installed = NO;
    }
  else if (!on && h->installed && !h->added && !h->unsure)
    {
      /* ours isn't on top: wrapped by another part (it stays in the chain
         and passes through), or left out of it when a wrapper from before
         activation was taken off under ours (it can't be told apart; see
         CromaticaHook.h). Said once. */
      NSLog(@"Cromatica: -[%s %s] has another method over ours; left in place", h->cls, h->sel);
      h->unsure = YES;
    }
}
