let get = function
  | Some v -> v
  | None -> ""

let format_zip z =
  if String.length z = 7 then
    Printf.sprintf "〒%s-%s"
      (String.sub z 0 3)
      (String.sub z 3 4)
  else z

let db_query sql =
  let db =
    Mysql.quick_connect
      ~host:"localhost"
      ~user:"cocozip"
      ~password:"BB4-QerHVORyNIzr"
      ~database:"zipcode_db"
      ()
  in

  let result = Mysql.exec db sql in
  let rows = ref [] in

  Mysql.iter result ~f:(fun row ->
    let zip  = get row.(0) in
    let pref = get row.(1) in
    let city = get row.(2) in
    let town = get row.(3) in
    let addr = pref ^ city ^ town in

    let line =
      Printf.sprintf "
      <tr>
        <td><span style='font-family:monospace; font-weight:bold; color:#5e5086;'>%s</span></td>
        <td><span style='font-size:1.1rem;'>%s</span></td>
        <td><div class='btn-box'>
          <button onclick=\"window.open('https://www.google.com/maps?q=%s','_blank')\" class='action-btn maps-btn'>MAP</button>
          <button onclick=\"window.open('https://chatgpt.com/?q=%s','_blank')\" class='action-btn ai-btn'>AI</button>
        </div></td>
      </tr>" (format_zip zip) addr addr addr
    in
    rows := line :: !rows
  );

  Mysql.disconnect db;
  let rows_html = String.concat "" (List.rev !rows) in
  if rows_html = "" then "<p style='text-align:center; padding:20px;'>該当なし</p>" 
  else "<div class='card'><table>" ^ rows_html ^ "</table></div>"

(* --- ヘッダーおよびボタンスタイルの反映 --- *)
let html_top qAddr qZip = Printf.sprintf {|
<!DOCTYPE html>
<html>
<head>
    <meta charset='utf-8'>
    <title>OCaml DB Service</title>
    <link rel='icon' href='https://ocaml.org/favicon.ico'>
    <style>
        body { margin: 0; font-family: sans-serif; background-color: #f0f2f5; }
        .header { background-color: #263238; color: white; padding: 0 20px; display: flex; align-items: center; justify-content: space-between; height: 65px; }
        .container { padding: 40px; max-width: 1000px; margin: 0 auto; }
        .search-row { display: flex; gap: 20px; margin-bottom: 20px; }
        .card { background: white; padding: 25px; border-radius: 8px; box-shadow: 0 4px 6px rgba(0,0,0,0.1); flex: 1; margin-bottom: 20px; }
        .btn-box { display: flex; gap: 8px; justify-content: flex-end; }
        .action-btn { padding: 8px 14px; border-radius: 6px; font-size: 13px; font-weight: bold; cursor: pointer; color: white; border: none; }
        .maps-btn { background-color: #ea4335; }
        .ai-btn { background-color: #10a37f; }
        
        /* ナビゲーションボタンのスタイル */
        .nav-btn {
            display: inline-flex;
            align-items: center;
            padding: 6px 16px;
            margin-right: 12px;
            border-radius: 20px;
            text-decoration: none;
            font-size: 13px;
            font-weight: bold;
            color: white;
            border: 1px solid rgba(255, 255, 255, 0.4);
            background-color: rgba(255, 255, 255, 0.1);
            transition: all 0.2s ease;
        }
        .nav-btn:hover {
            background-color: white;
            color: #007d9c;
            transform: translateY(-1px);
        }

        input[name] { width: 100%%; box-sizing: border-box; padding: 12px; border: 1px solid #ddd; border-radius: 4px; }
        input[type='submit'] { width: 100%%; padding: 12px; background-color: #e9573f; color: white; border: none; border-radius: 4px; cursor: pointer; font-weight: bold; margin-top: 10px; }
        table { width: 100%%; border-collapse: collapse; }
        td { border-bottom: 1px solid #eee; padding: 12px; }
    </style>
</head>
<body>
    <div class='header'>
        <div style='display:flex; align-items:center;'>
            <img src='https://ocaml.org/favicon.ico' style='height:30px;margin-right:15px;'>
            <span style='font-size:1.8rem; font-weight:bold;'>OCaml DB サービス</span>
        </div>
        
        <div style='display:flex; align-items:center;'>
            <a href='https://ja.wikipedia.org/wiki/OCaml' target='_blank' class='nav-btn'>Info</a>
            <a href='/docs/readme.html' class='nav-btn'>ReadMe</a>
            
            <img src='https://sv1.etech21.net/assets/eTech21.png' style='height:35px; margin-right:10px;'>
            <span style='font-size:1.2rem; color:#ccc; font-weight:bold;'>e-Tech21.net</span>
        </div>
    </div>
    <div class='container'>
        <div class='search-row'>
            <div class='card'>
                <form action='/' method='GET'>
                    <input name='addr' placeholder='住所から調べる' value='%s'>
                    <input type='submit' value='検索'>
                </form>
            </div>
            <div class='card'>
                <form action='/' method='GET'>
                    <input name='zip' placeholder='郵便番号から調べる' maxlength='7' value='%s'>
                    <input type='submit' value='検索'>
                </form>
            </div>
        </div>
|} qAddr qZip

let html_bottom = "</div></body></html>"

let callback _conn req _body =
  let uri = Cohttp.Request.uri req in
  let q = Uri.query uri in
  let qAddr = List.assoc_opt "addr" q |> (function Some [x] -> x | _ -> "") in
  let qZip  = List.assoc_opt "zip" q  |> (function Some [x] -> x | _ -> "") in

  let sql = 
    match List.assoc_opt "zip" q with
    | Some [z] -> Printf.sprintf "SELECT zipcode,prefectures,city,town FROM zipcode WHERE zipcode LIKE '%s%%' LIMIT 50" z
    | _ -> (match List.assoc_opt "addr" q with
           | Some [a] -> Printf.sprintf "SELECT zipcode,prefectures,city,town FROM zipcode WHERE CONCAT(prefectures,city,town) LIKE '%%%s%%' LIMIT 50" a
           | _ -> "SELECT zipcode,prefectures,city,town FROM zipcode ORDER BY RAND() LIMIT 10")
  in

  let result_content = db_query sql in
  let body = (html_top qAddr qZip) ^ result_content ^ html_bottom in
  Cohttp_lwt_unix.Server.respond_string ~status:`OK ~body ()

let () =
  let config = Cohttp_lwt_unix.Server.make ~callback () in
  let mode = `TCP (`Port 8117) in
  Printf.printf "OCaml ZIP server http://127.0.0.1:8117\n%!";
  Lwt_main.run (Cohttp_lwt_unix.Server.create ~mode config)
