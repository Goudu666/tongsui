// 把服务器的规则（server/build/index.js，和 Nakama 上跑的是同一份）装进安装包里跑：一台 QuickJS，包成 Godot 的一个类 TongsuiRules。
// 只有两个方法，字符串进、字符串出；房间、存档、一秒几跳都在 JS（web/local.js）和 GDScript（client/scripts/net/rules_box.gd）里。
//   boot(code) → ""，出了错是 "!" 加那句话
//   invoke(fn, a, b) → 全局函数 fn(a, b) 的结果；出了错是 "!" 加那句话（正常的结果前面加 "="）
// 一台 TongsuiRules 同一时刻只许一个线程用，换线程没关系（每回进来都重认一次栈顶）。
// 直接用 Godot 的 C 接口，不经 godot-cpp。怎么编见 native/build.sh。
#include <stdlib.h>
#include <string.h>

#include "gdextension_interface.h"
#include "quickjs.h"

#define API __attribute__((visibility("default")))
#define CLASS "TongsuiRules"
// 安卓上新开的线程栈只有 1 MB，给 Godot 自己留一截
#define STACK (640 * 1024)

typedef struct { void *p; } Str;      // String、StringName 都是一个指针那么大

typedef struct {
	JSRuntime *rt;
	JSContext *ctx;
} Box;

static GDExtensionClassLibraryPtr lib;
static GDExtensionInterfaceStringNameNewWithLatin1Chars name_new;
static GDExtensionInterfaceStringNewWithUtf8CharsAndLen2 str_new;
static GDExtensionInterfaceStringToUtf8Chars str_utf8;
static GDExtensionInterfaceClassdbConstructObject2 construct;
static GDExtensionInterfaceObjectSetInstance set_instance;
static GDExtensionInterfaceClassdbRegisterExtensionClass5 reg_class;
static GDExtensionInterfaceClassdbRegisterExtensionClassMethod reg_method;
static GDExtensionInterfaceClassdbUnregisterExtensionClass unreg_class;
static GDExtensionPtrDestructor str_free, name_free;
static GDExtensionVariantFromTypeConstructorFunc any_from_str;
static GDExtensionTypeFromVariantConstructorFunc str_from_any;

// ---------------- 字符串 ----------------

static char *utf8(GDExtensionConstStringPtr s, size_t *len) {
	GDExtensionInt n = str_utf8(s, NULL, 0);
	char *b = malloc((size_t)n + 1);
	str_utf8(s, b, n);
	b[n] = 0;
	*len = (size_t)n;
	return b;
}

/** r 已经是一个好好的 String：先放掉再写 */
static void put(Str *r, char mark, const char *s, size_t n) {
	char *b = malloc(n + 1);
	b[0] = mark;
	memcpy(b + 1, s, n);
	str_free(r);
	str_new(r, b, (GDExtensionInt)(n + 1));
	free(b);
}

static void put_error(Str *r, JSContext *ctx) {
	JSValue e = JS_GetException(ctx);
	JSValue stack = JS_IsError(e) ? JS_GetPropertyStr(ctx, e, "stack") : JS_UNDEFINED;
	const char *a = JS_ToCString(ctx, e), *b = JS_IsString(stack) ? JS_ToCString(ctx, stack) : NULL;
	size_t na = a ? strlen(a) : 0, nb = b ? strlen(b) : 0;
	char *s = malloc(na + nb + 2);
	memcpy(s, a ? a : "", na);
	s[na] = '\n';
	memcpy(s + na + 1, b ? b : "", nb);
	put(r, '!', s, na + 1 + nb);
	free(s);
	if (a) JS_FreeCString(ctx, a);
	if (b) JS_FreeCString(ctx, b);
	JS_FreeValue(ctx, stack);
	JS_FreeValue(ctx, e);
}

/** 把排着队的 Promise 走完 */
static void jobs(Box *b) {
	JSContext *c;
	while (JS_ExecutePendingJob(b->rt, &c) > 0) {}
}

// ---------------- 两个方法 ----------------

static void box_boot(Box *b, const Str *code, Str *ret) {
	if (b->ctx) JS_FreeContext(b->ctx);
	if (b->rt) JS_FreeRuntime(b->rt);
	b->rt = JS_NewRuntime();
	JS_SetMaxStackSize(b->rt, STACK);
	JS_UpdateStackTop(b->rt);
	b->ctx = JS_NewContext(b->rt);
	size_t n;
	char *s = utf8(code, &n);
	JSValue v = JS_Eval(b->ctx, s, n, "rules.js", JS_EVAL_TYPE_GLOBAL);
	free(s);
	if (JS_IsException(v)) put_error(ret, b->ctx);
	else str_free(ret), str_new(ret, "", 0);
	JS_FreeValue(b->ctx, v);
	jobs(b);
}

static void box_invoke(Box *b, const Str *fn, const Str *a0, const Str *a1, Str *ret) {
	if (!b->ctx) {
		put(ret, '!', "还没装规则", strlen("还没装规则"));
		return;
	}
	JS_UpdateStackTop(b->rt);
	size_t n;
	char *s = utf8(fn, &n);
	JSValue g = JS_GetGlobalObject(b->ctx), f = JS_GetPropertyStr(b->ctx, g, s), args[2];
	free(s);
	s = utf8(a0, &n);
	args[0] = JS_NewStringLen(b->ctx, s, n);
	free(s);
	s = utf8(a1, &n);
	args[1] = JS_NewStringLen(b->ctx, s, n);
	free(s);
	JSValue v = JS_Call(b->ctx, f, g, 2, args);
	if (JS_IsException(v)) {
		put_error(ret, b->ctx);
	} else if (JS_IsUndefined(v) || JS_IsNull(v)) {
		put(ret, '=', "", 0);
	} else {
		const char *o = JS_ToCStringLen(b->ctx, &n, v);
		put(ret, '=', o ? o : "", o ? n : 0);
		if (o) JS_FreeCString(b->ctx, o);
	}
	JS_FreeValue(b->ctx, v);
	JS_FreeValue(b->ctx, args[0]);
	JS_FreeValue(b->ctx, args[1]);
	JS_FreeValue(b->ctx, f);
	JS_FreeValue(b->ctx, g);
	jobs(b);
}

static void run(intptr_t which, Box *b, const Str *const *a, Str *ret) {
	if (which == 0) box_boot(b, a[0], ret);
	else box_invoke(b, a[0], a[1], a[2], ret);
}

static void ptrcall(void *u, GDExtensionClassInstancePtr self, const GDExtensionConstTypePtr *a, GDExtensionTypePtr ret) {
	run((intptr_t)u, self, (const Str *const *)a, ret);
}

static void varcall(void *u, GDExtensionClassInstancePtr self, const GDExtensionConstVariantPtr *a, GDExtensionInt n, GDExtensionVariantPtr ret, GDExtensionCallError *err) {
	GDExtensionInt want = (intptr_t)u == 0 ? 1 : 3;
	if (n != want) {
		err->error = n < want ? GDEXTENSION_CALL_ERROR_TOO_FEW_ARGUMENTS : GDEXTENSION_CALL_ERROR_TOO_MANY_ARGUMENTS;
		err->expected = (int32_t)want;
		return;
	}
	Str s[3], r;
	const Str *p[3];
	for (int i = 0; i < n; i++) {
		str_from_any(&s[i], (GDExtensionVariantPtr)a[i]);
		p[i] = &s[i];
	}
	str_new(&r, "", 0);
	run((intptr_t)u, self, p, &r);
	any_from_str(ret, &r);
	str_free(&r);
	for (int i = 0; i < n; i++) str_free(&s[i]);
	err->error = GDEXTENSION_CALL_OK;
}

// ---------------- 登记 ----------------

static GDExtensionObjectPtr create(void *u, GDExtensionBool notify) {
	(void)u, (void)notify;
	Str cls, parent;
	name_new(&cls, CLASS, 0);
	name_new(&parent, "RefCounted", 0);
	GDExtensionObjectPtr o = construct(&parent);
	set_instance(o, &cls, calloc(1, sizeof(Box)));
	name_free(&cls);
	name_free(&parent);
	return o;
}

static void destroy(void *u, GDExtensionClassInstancePtr self) {
	(void)u;
	Box *b = self;
	if (!b) return;
	if (b->rt) JS_UpdateStackTop(b->rt);
	if (b->ctx) JS_FreeContext(b->ctx);
	if (b->rt) JS_FreeRuntime(b->rt);
	free(b);
}

static void method(Str *cls, const char *name, intptr_t which, int argc) {
	Str n, empty_name, empty, arg[3];
	static const char *const names[3] = { "a", "b", "c" };
	name_new(&n, name, 0);
	name_new(&empty_name, "", 0);
	str_new(&empty, "", 0);
	GDExtensionPropertyInfo info[3], ret = { GDEXTENSION_VARIANT_TYPE_STRING, &empty_name, &empty_name, 0, &empty, 6 };
	GDExtensionClassMethodArgumentMetadata meta[3] = { GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE, GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE, GDEXTENSION_METHOD_ARGUMENT_METADATA_NONE };
	for (int i = 0; i < 3; i++) {
		name_new(&arg[i], names[i], 0);
		info[i] = ret;
		info[i].name = &arg[i];
	}
	GDExtensionClassMethodInfo m = { 0 };
	m.name = &n;
	m.method_userdata = (void *)which;
	m.call_func = varcall;
	m.ptrcall_func = ptrcall;
	m.method_flags = GDEXTENSION_METHOD_FLAGS_DEFAULT;
	m.has_return_value = 1;
	m.return_value_info = &ret;
	m.argument_count = (uint32_t)argc;
	m.arguments_info = info;
	m.arguments_metadata = meta;
	reg_method(lib, cls, &m);
	for (int i = 0; i < 3; i++) name_free(&arg[i]);
	name_free(&n);
	name_free(&empty_name);
	str_free(&empty);
}

static void up(void *u, GDExtensionInitializationLevel level) {
	(void)u;
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	Str cls, parent;
	name_new(&cls, CLASS, 0);
	name_new(&parent, "RefCounted", 0);
	GDExtensionClassCreationInfo5 info = { 0 };
	info.is_exposed = 1;
	info.create_instance_func = create;
	info.free_instance_func = destroy;
	reg_class(lib, &cls, &parent, &info);
	method(&cls, "boot", 0, 1);
	method(&cls, "invoke", 1, 3);
	name_free(&cls);
	name_free(&parent);
}

static void down(void *u, GDExtensionInitializationLevel level) {
	(void)u;
	if (level != GDEXTENSION_INITIALIZATION_SCENE) return;
	Str cls;
	name_new(&cls, CLASS, 0);
	unreg_class(lib, &cls);
	name_free(&cls);
}

API GDExtensionBool rules_init(GDExtensionInterfaceGetProcAddress get, GDExtensionClassLibraryPtr library, GDExtensionInitialization *init) {
	lib = library;
	name_new = (GDExtensionInterfaceStringNameNewWithLatin1Chars)get("string_name_new_with_latin1_chars");
	str_new = (GDExtensionInterfaceStringNewWithUtf8CharsAndLen2)get("string_new_with_utf8_chars_and_len2");
	str_utf8 = (GDExtensionInterfaceStringToUtf8Chars)get("string_to_utf8_chars");
	construct = (GDExtensionInterfaceClassdbConstructObject2)get("classdb_construct_object2");
	set_instance = (GDExtensionInterfaceObjectSetInstance)get("object_set_instance");
	reg_class = (GDExtensionInterfaceClassdbRegisterExtensionClass5)get("classdb_register_extension_class5");
	reg_method = (GDExtensionInterfaceClassdbRegisterExtensionClassMethod)get("classdb_register_extension_class_method");
	unreg_class = (GDExtensionInterfaceClassdbUnregisterExtensionClass)get("classdb_unregister_extension_class");
	GDExtensionInterfaceVariantGetPtrDestructor dtor = (GDExtensionInterfaceVariantGetPtrDestructor)get("variant_get_ptr_destructor");
	str_free = dtor(GDEXTENSION_VARIANT_TYPE_STRING);
	name_free = dtor(GDEXTENSION_VARIANT_TYPE_STRING_NAME);
	any_from_str = ((GDExtensionInterfaceGetVariantFromTypeConstructor)get("get_variant_from_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	str_from_any = ((GDExtensionInterfaceGetVariantToTypeConstructor)get("get_variant_to_type_constructor"))(GDEXTENSION_VARIANT_TYPE_STRING);
	init->minimum_initialization_level = GDEXTENSION_INITIALIZATION_SCENE;
	init->initialize = up;
	init->deinitialize = down;
	return 1;
}
