import 'package:path/path.dart';
import 'package:sqflite/sqflite.dart';

class DBHelper {
  Database? db;
  bool is_dbopen=false;
  String db_name="";
  DBHelper(String db_name)   {
    this.db_name=db_name;
  }

  Future<bool> databaseExists() async {
    var databasesPath = await getDatabasesPath();
    String path =   join(databasesPath,db_name);
    return databaseFactory.databaseExists(path);
    //return databaseFactory.databaseExists(db_name);
  }

  Future<void> open_db() async {
    //print("db opening");
    var databasesPath = await getDatabasesPath();
    String path = join(databasesPath,db_name);
    //print("-->$path");
    db = await openDatabase(path, version: 1, onCreate: (Database db, int version) async {
       await db.execute( 'CREATE TABLE settings ('
           'id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,'
           ' settings TEXT,'
           ' value TEXT '
           ')');

       await db.execute( 'CREATE TABLE complaint ('
           'id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,'
           ' incident_type TEXT,'
           ' latlng TEXT,'
           ' county TEXT,'
           ' location_string TEXT,'
           ' complaint TEXT,'
           ' complain_details TEXT,'
           ' photo TEXT,'
           ' status TEXT,'
           ' dated TEXT,'
           ' time TEXT,'
           ' indexed TEXT,'
           ' rate TEXT,'
           ' step TEXT,'
           ' ticket_number TEXT,'
           ' channel TEXT'
           ')');


       await db.execute('CREATE TABLE complaint_chat ('
           'id INTEGER PRIMARY KEY AUTOINCREMENT NOT NULL,'
           ' ticket_number TEXT,'
           ' message TEXT,'
           ' quotedid TEXT,'
           ' dated TEXT,'
           ' timed TEXT,'
           ' indexed TEXT,'
           ' status TEXT,'
           ' remoteid TEXT,'
           ' type TEXT'
           ')');

    }, onOpen: (Database db) async {
      is_dbopen = true;
      //print("db is open");
     });
  }

  Future<void> del_db() async {
      var databasesPath = await getDatabasesPath();
      String path = join(databasesPath,db_name);
// Delete the database
      await deleteDatabase(path);
  }
  Future<int?> insertValue_query(String query ) async {
    int result=await db!.rawInsert(query);
    return result;
  }

  Future<int?> updateRow_query(String query, List<Object> values ) async {
    int result=await db!.rawUpdate(query,values);
    return result;
  }

  Future<int?> deleteRow_query(String query ) async {
    int result= await  db!.rawDelete(query);
    return result;
  }
  Future<String?> fetchValue_query(String query, String? field) async {
    String result="";
    if(field!="") {
      List<Map> rs_= await db!.rawQuery(query);
      if(rs_.isNotEmpty){result= rs_[0][field].toString();}
    }
    return result;
  }

  Future<List<Map>?> fetchArray_query(String query) async {
    List<Map> rs_ = await db!.rawQuery(query);
    return rs_;
  }

  Future<void> close_db()
  async {
    await db!.close();
  }

}