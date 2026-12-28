# The ads bring WorkManager and Room, whose own rules here keep these classes
# but not the constructors they are made with. Nothing calls those in code, so R8
# removed them. Without the first the app crashed as soon as it was opened, and
# without the second the ads could not finish their work in the background.
-keep class * extends androidx.room.RoomDatabase {
    <init>();
}
-keep class * extends androidx.work.InputMerger {
    <init>();
}
