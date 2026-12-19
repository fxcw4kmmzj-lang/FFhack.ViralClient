#import "Hook.h"
#include <dlfcn.h>
#include <mach-o/dyld.h>
#include <unistd.h>

struct Il2 {
    void *h = nullptr;
    decltype(&il2cpp_domain_get) domain_get;
    decltype(&il2cpp_thread_attach) thread_attach;
    decltype(&il2cpp_domain_get_assemblies) domain_get_assemblies;
    decltype(&il2cpp_assembly_get_image) assembly_get_image;
    decltype(&il2cpp_image_get_class_count) image_get_class_count;
    decltype(&il2cpp_image_get_class) image_get_class;
    decltype(&il2cpp_class_get_name) class_get_name;
    decltype(&il2cpp_class_get_namespace) class_get_namespace;
    decltype(&il2cpp_class_from_name) class_from_name;
    decltype(&il2cpp_class_get_field_from_name) class_get_field_from_name;
    decltype(&il2cpp_field_get_offset) field_get_offset;
    decltype(&il2cpp_field_static_get_value) field_static_get_value;
    decltype(&il2cpp_class_get_method_from_name) class_get_method_from_name;
    decltype(&il2cpp_class_get_property_from_name) class_get_property_from_name;
    decltype(&il2cpp_property_get_get_method) property_get_get_method;
    decltype(&il2cpp_class_get_type) class_get_type;
    decltype(&il2cpp_type_get_object) type_get_object;
    decltype(&il2cpp_runtime_invoke) runtime_invoke;
    decltype(&il2cpp_object_get_class) object_get_class;
    decltype(&il2cpp_string_new) string_new;
};

static Il2 il;

#define RESOLVE(f) il.f = (decltype(il.f))dlsym(il.h, "il2cpp_" #f); \
    if (!il.f) { FFLog(@"missing il2cpp_%s", #f); return false; }

bool FFResolveIL2CPP(void) {
    if (il.h) return true;
    const char *cands[] = {
        "@rpath/UnityFramework.framework/UnityFramework",
        "UnityFramework"
    };
    for (const char *c : cands) { il.h = dlopen(c, RTLD_NOW); if (il.h) break; }
    if (!il.h) {
        for (uint32_t i = 0; i < _dyld_image_count(); i++) {
            const char *name = _dyld_get_image_name(i);
            if (name && strstr(name, "UnityFramework")) {
                il.h = dlopen(name, RTLD_NOW);
                if (il.h) break;
            }
        }
    }
    if (!il.h) { FFLog(@"UnityFramework not loadable: %s", dlerror()); return false; }

    RESOLVE(domain_get) RESOLVE(thread_attach) RESOLVE(domain_get_assemblies)
    RESOLVE(assembly_get_image) RESOLVE(image_get_class_count) RESOLVE(image_get_class)
    RESOLVE(class_get_name) RESOLVE(class_get_namespace) RESOLVE(class_from_name)
    RESOLVE(class_get_field_from_name) RESOLVE(field_get_offset) RESOLVE(field_static_get_value)
    RESOLVE(class_get_method_from_name) RESOLVE(class_get_property_from_name)
    RESOLVE(property_get_get_method) RESOLVE(class_get_type) RESOLVE(type_get_object)
    RESOLVE(runtime_invoke) RESOLVE(object_get_class) RESOLVE(string_new)

    void *dom = il.domain_get();
    if (!dom) return false;
    il.thread_attach(dom);
    FFLog(@"il2cpp api resolved");
    return true;
}

void *FFFindClass(const char *ns, const char *name) {
    if (!il.h) return nullptr;
    size_t n = 0;
    void **asms = il.domain_get_assemblies(il.domain_get(), &n);
    for (size_t i = 0; i < n; i++) {
        void *img = il.assembly_get_image(asms[i]);
        if (!img) continue;
        if (ns) {
            void *k = il.class_from_name(img, ns, name);
            if (k) return k;
            continue;
        }
        size_t cn = il.image_get_class_count(img);
        for (size_t c = 0; c < cn; c++) {
            void *k = il.image_get_class(img, c);
            if (k && strcmp(il.class_get_name(k), name) == 0) return k;
        }
    }
    return nullptr;
}

void *FFFindClassByFields(const std::vector<std::string> &fields) {
    if (!il.h) return nullptr;
    size_t n = 0;
    void **asms = il.domain_get_assemblies(il.domain_get(), &n);
    for (size_t i = 0; i < n; i++) {
        void *img = il.assembly_get_image(asms[i]);
        if (!img) continue;
        size_t cn = il.image_get_class_count(img);
        for (size_t c = 0; c < cn; c++) {
            void *k = il.image_get_class(img, c);
            if (!k) continue;
            bool hasAll = true;
            for (const auto &f : fields) {
                if (!il.class_get_field_from_name(k, f.c_str())) {
                    hasAll = false;
                    break;
                }
            }
            if (hasAll) return k;
        }
    }
    return nullptr;
}

void *FFFieldOffset(void *klass, const std::vector<std::string> &names) {
    if (!klass) return (void *)-1;
    for (auto &n : names) {
        void *f = il.class_get_field_from_name(klass, n.c_str());
        if (f) return (void *)il.field_get_offset(f);
    }
    return (void *)-1;
}

void *FFObjectClass(void *obj) { return obj ? il.object_get_class(obj) : nullptr; }
void *FFInvoke(void *m, void *obj, void **p) { return m ? il.runtime_invoke(m, obj, p, nullptr) : nullptr; }
void *FFString(const char *s) { return il.string_new ? il.string_new(s) : nullptr; }

int32_t FFArrayLength(void *arr) { return arr ? *(int32_t *)((char *)arr + 0x18) : 0; }
void *FFArrayAt(void *arr, int i) { return *(void **)((char *)arr + 0x20 + (size_t)i * 8); }

extern "C" {
void  *il2cpp_domain_get(void) { return il.domain_get(); }
void  *il2cpp_thread_attach(void *d) { return il.thread_attach(d); }
void **il2cpp_domain_get_assemblies(void *d, size_t *n) { return il.domain_get_assemblies(d, n); }
void  *il2cpp_assembly_get_image(void *a) { return il.assembly_get_image(a); }
size_t il2cpp_image_get_class_count(void *i) { return il.image_get_class_count(i); }
void  *il2cpp_image_get_class(void *i, size_t c) { return il.image_get_class(i, c); }
const char *il2cpp_class_get_name(void *k) { return il.class_get_name(k); }
const char *il2cpp_class_get_namespace(void *k) { return il.class_get_namespace(k); }
void  *il2cpp_class_from_name(void *i, const char *ns, const char *n) { return il.class_from_name(i, ns, n); }
void  *il2cpp_class_get_field_from_name(void *k, const char *n) { return il.class_get_field_from_name(k, n); }
size_t il2cpp_field_get_offset(void *f) { return il.field_get_offset(f); }
void   il2cpp_field_static_get_value(void *f, void *v) { il.field_static_get_value(f, v); }
void  *il2cpp_class_get_method_from_name(void *k, const char *n, int c) { return il.class_get_method_from_name(k, n, c); }
void  *il2cpp_class_get_property_from_name(void *k, const char *n) { return il.class_get_property_from_name(k, n); }
void  *il2cpp_property_get_get_method(void *p) { return il.property_get_get_method(p); }
void  *il2cpp_class_get_type(void *k) { return il.class_get_type(k); }
void  *il2cpp_type_get_object(void *t) { return il.type_get_object(t); }
void  *il2cpp_runtime_invoke(void *m, void *o, void **p, void **e) { return il.runtime_invoke(m, o, p, e); }
void  *il2cpp_object_get_class(void *o) { return il.object_get_class(o); }
void  *il2cpp_string_new(const char *s) { return il.string_new(s); }
}
