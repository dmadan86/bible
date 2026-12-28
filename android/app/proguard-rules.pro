# The ads bring WorkManager, which keeps its work in a Room database. Room makes
# that database by its name, through a constructor that nothing calls in code.
# R8 therefore removed it, and the app crashed as soon as it was opened.
-keep class * extends androidx.room.RoomDatabase {
    <init>();
}
