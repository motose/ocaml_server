open Mariadb
module M = Mariadb.Blocking

(* --- DB操作ロジック --- *)

let search_db sql_pattern param =
  let conn_result = M.connect 
    ~host:"localhost" 
    ~user:"cocozip" 
    ~pass:"BB4-QerHVORyNIzr" 
    ~db:"zipcode_db" 
    ~port:3306 () 
  in
  match conn_result with
  | Error (code, msg) -> 
      Printf.eprintf "Connect error %d: %s\n" code msg; []
  | Ok m ->
      let query = Printf.sprintf sql_pattern param in
      match M.prepare m query with
      | Error _ -> let _ = M.close m in []
      | Ok stmt ->
          match M.Stmt.execute stmt [||] with
          | Error _ -> let _ = M.close m in []
          | Ok res ->
              let rec fetch_all acc =
                match M.Res.fetch (module M.Row.Array) res with
                | Ok (Some row) -> fetch_all (row :: acc)
                | _ -> List.rev acc
              in
              let data = fetch_all [] in
              let _ = M.close m in
              data

(* フィールドから文字列を安全に取り出すヘルパー *)
let get_str row idx = 
  if idx >= Array.length row then ""
  else 
    (* Mariadbモジュールの内容をこの match 式の中だけで有効にする *)
    let open Mariadb in
    match row.(idx) with
    | M.Field.String s -> s
    | Field.Bytes b -> Bytes.to_string b
    | _ -> ""

(* --- UI/HTML テンプレート --- *)

let render_page rows qAddr qZip =
  let rows_html = rows |> List.map (fun row ->
    let zip = get_str row 0 in
    let pref = get_str row 1 in
    let city = get_str row 2 in
    let town = get_str row 3 in
    let full = pref ^ city ^ town in
    let zip_fmt = 
      if String.length zip >= 7 then 
        Printf.sprintf "%s-%s" (String.sub zip 0 3) (String.sub zip 3 4)
      else zip 
    in
    Printf.sprintf "<tr>
      <td><span style='font-family:monospace; font-weight:bold; color:#5e5086;'>〒%s</span></td>
      <td><span style='font-size:1.1rem;'>%s</span></td>
      <td><div class='btn-box'>
        <button onclick=\"openMap('%s')\" class='action-btn maps-btn'>MAP</button>
        <button onclick=\"openAI('%s')\" class='action-btn ai-btn'>AI</button>
      </div></td>
    </tr>" zip_fmt full full full
  ) |> String.concat "" in

  let content = Printf.sprintf {|
    <div class='search-row'>
        <div class='card'>
            <h2>住所検索</h2>
            <form action='/' method='GET'>
                <input type='text' name='addr' placeholder='新宿区歌舞伎町' value='%s'>
                <button type='submit' class='search-btn'>住所から調べる</button>
            </form>
        </div>
        <div class='card'>
            <h2>郵便番号検索</h2>
            <form action='/' method='GET'>
                <input type='text' name='q' placeholder='1600021' maxlength='7' value='%s'>
                <button type='submit' class='search-btn'>番号から調べる</button>
            </form>
        </div>
    </div>
    %s
  |} qAddr qZip (if rows_html = "" then "" else "<div class='card'><table>" ^ rows_html ^ "</table></div>") in

  Printf.sprintf {|
<!DOCTYPE html>
<html>
<head>
    <meta charset='utf-8'>
    <title>OCaml DB サービス</title>
    <link rel='icon' href='https://ocaml.org/favicon.ico'>
    <style>
        body { margin: 0; font-family: sans-serif; background-color: #f0f2f5; }
        .header { background-color: #263238; color: white; padding: 0 20px; display: flex; align-items: center; justify-content: space-between; height: 65px; }
        .container { padding: 40px; max-width: 1000px; margin: 0 auto; }
        .search-row { display: flex; gap: 20px; margin-bottom: 20px; }
        .card { background: white; padding: 25px; border-radius: 8px; box-shadow: 0 4px 6px rgba(0,0,0,0.1); flex: 1; }
        .btn-box { display: flex; gap: 8px; justify-content: flex-end; }
        .action-btn { display: inline-flex; align-items: center; gap: 6px; padding: 8px 14px; border-radius: 6px; text-decoration: none; font-size: 13px; font-weight: bold; cursor: pointer; color: white; border: none; }
        .maps-btn { background-color: #ea4335; }
        .ai-btn { background-color: #10a37f; }
        input[type='text'] { width: 100%%; box-sizing: border-box; padding: 12px; border: 1px solid #ddd; border-radius: 4px; }
        button.search-btn {
            width: 100%%; padding: 12px; background-color: #e9573f; color: white; border: none; border-radius: 4px;
            cursor: pointer; font-weight: bold; margin-top: 10px; transition: background-color 0.2s;
        }
        button.search-btn:hover { background-color: #d84a32; }
        table { width: 100%%; border-collapse: collapse; margin-top: 20px; }
        td { border-bottom: 1px solid #eee; padding: 12px; }
        .nav-btn {
            display: inline-flex; align-items: center; padding: 6px 16px; margin-right: 12px;
            border-radius: 20px; text-decoration: none; font-size: 13px; font-weight: bold;
            color: white; border: 1px solid rgba(255, 255, 255, 0.4);
            background-color: rgba(255, 255, 255, 0.1); transition: all 0.2s ease;
        }
        .nav-btn:hover { background-color: white; color: #263238; transform: translateY(-1px); }
    </style>
    <script>
        function openMap(addr) { window.open('https://www.google.com/maps/search/' + encodeURIComponent(addr), '_blank'); }
        function openAI(addr) { window.open('https://chatgpt.com/?q=' + encodeURIComponent(addr + ' について詳しく教えて'), '_blank'); }
    </script>
</head>
<body>
    <div class='header'>
        <div style='display:flex; align-items:center;'>
            <img src='https://ocaml.org/_/MDBjN2M4YjIxY2Y1YWExZWE3Njk4M2FiZTg1NWZjNTM/logo-with-name.svg' style='height:35px;margin-right:15px;' alt='OCaml'>
            <span style='font-size:1.8rem; font-weight:bold;'>OCaml DB サービス</span>
        </div>
        <div style='display:flex; align-items:center;'>
            <a href='https://ja.wikipedia.org/wiki/OCaml' target='_blank' class='nav-btn'>Info</a>
            <a href='/docs/readme.html' class='nav-btn'>ReadMe</a>
            <img src='https://sv1.etech21.net/assets/eTech21.png' style='height:35px;margin-right:10px;' alt='Logo'>
            <span style='font-size:1.2rem;color:#ccc;'>e-Tech21.net</span>
        </div>
    </div>
    <div class='container'>%s</div>
</body>
</html>|} qAddr qZip content

(* --- メインエントリポイント --- *)

let () =
  Dream.run ~interface:"127.0.0.1" ~port:8117
  @@ Dream.logger
  @@ Dream.router [
    Dream.get "/" (fun request ->
      let qAddr = Dream.query request "addr" |> Option.value ~default:"" in
      let qZip = Dream.query request "q" |> Option.value ~default:"" in
      let rows = 
        if qAddr <> "" then 
          search_db "SELECT zipcode, prefectures, city, town FROM zipcode WHERE CONCAT(prefectures, city, town) LIKE '%%%s%%' LIMIT 50" qAddr
        else if qZip <> "" then
          search_db "SELECT zipcode, prefectures, city, town FROM zipcode WHERE zipcode LIKE '%s%%' LIMIT 50" qZip
        else []
      in
      Dream.html (render_page rows qAddr qZip)
    );
  ]
