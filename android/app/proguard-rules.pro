-dontwarn org.tensorflow.**

# MlKitInitProvider constructs these manifest-registered components via reflection.
-keep,allowoptimization class com.google.mlkit.** implements com.google.firebase.components.ComponentRegistrar {
    public <init>();
}
