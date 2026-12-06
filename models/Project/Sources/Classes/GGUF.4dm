property lmstudio_models : 4D:C1709.Folder
property ollama_library : 4D:C1709.Folder
property nomic_ai_gpt4all : 4D:C1709.Folder
property huggingface_hub : 4D:C1709.Folder

Class constructor
	
	This:C1470.lmstudio_models:=Folder:C1567(fk home folder:K87:24).folder(".lmstudio/models")
	This:C1470.ollama_library:=Folder:C1567(fk home folder:K87:24).folder(".ollama/models/manifests/registry.ollama.ai/library")
	This:C1470.nomic_ai_gpt4all:=Folder:C1567(fk user preferences folder:K87:10).parent.folder("nomic.ai/GPT4All")
	This:C1470.huggingface_hub:=This:C1470._huggingface_hub()
	
	
Function list() : Collection
	
	return This:C1470._lmstudio().combine(This:C1470._ollama()).combine(This:C1470._gpt4all()).combine(This:C1470._huggingface())
	
Function _reduce_lmstudio($item : Object)
	
	$item.accumulator.combine($item.value.files(fk recursive:K87:7 | fk ignore invisible:K87:22).query("extension == :1"; ".gguf"))
	
Function _gpt4all() : Collection
	
	return This:C1470.nomic_ai_gpt4all.files().query("extension == :1"; ".gguf").map(This:C1470._map_lmstudio)
	
Function _lmstudio() : Collection
	
	return This:C1470.lmstudio_models.folders().reduce(This:C1470._reduce_lmstudio; []).map(This:C1470._map_lmstudio)
	
Function _map_lmstudio($item : Object)
	
	$item.result:={file: $item.value; name: $item.value.name}
	
Function _map_ollama($item : Object)
	
	var $result : Object
	$result:={\
		name: $item.value.fullName; \
		file: $item.value.files(fk ignore invisible:K87:22).first()\
		}
	
	If ($result.file#Null:C1517)
		$result.name:=[$result.name; $result.file.fullName].join(":")
		$result.manifest:=JSON Parse:C1218($result.file.getText(); Is object:K8:27)
		$result.digest:=$result.manifest.layers.query("mediaType == :1"; "application/vnd.ollama.image.model").first()
		If ($result.digest#Null:C1517)
			$result.digest:=$result.digest.digest
			$result.file:=$result.file.parent.parent.parent.parent.parent.folder("blobs").file(Replace string:C233($result.digest; ":"; "-"; *))
			$item.result:=$result
		End if 
	End if 
	
Function _ollama() : Collection
	
	return This:C1470.ollama_library.folders().map(This:C1470._map_ollama).extract("file"; "file"; "name"; "name")
	
Function _huggingface() : Collection
	
	var $results : Collection
	var $model; $snapshot : 4D:C1709.Folder
	var $ref; $file : 4D:C1709.File
	var $repo; $commit : Text
	
	$results:=[]
	
	For each ($model; This:C1470.huggingface_hub.folders(fk ignore invisible:K87:22).query("fullName == :1"; "models--@"))
		//models--{org}--{name} -> {org}/{name}
		$repo:=Replace string:C233(Substring:C12($model.fullName; Length:C16("models--")+1); "--"; "/"; *)
		For each ($ref; $model.folder("refs").files(fk ignore invisible:K87:22))
			$commit:=Replace string:C233(Replace string:C233($ref.getText(); Line feed:K15:40; ""; *); Carriage return:K15:38; ""; *)
			If ($commit#"")
				$snapshot:=$model.folder("snapshots").folder($commit)
				If ($snapshot.exists)
					For each ($file; $snapshot.files(fk recursive:K87:7 | fk ignore invisible:K87:22).query("extension == :1"; ".gguf"))
						$results.push({file: $file; name: $file.name+":"+$ref.fullName; repo: $repo})
					End for each 
				End if 
			End if 
		End for each 
	End for each 
	
	return $results
	
Function _huggingface_hub() : 4D:C1709.Folder
	
	//same resolution order as huggingface_hub (constants.py)
	var $path : Text
	
	$path:=This:C1470._getenv("HF_HUB_CACHE")
	If ($path="")
		$path:=This:C1470._getenv("HUGGINGFACE_HUB_CACHE")  //legacy
	End if 
	If ($path#"")
		return This:C1470._folder($path)
	End if 
	
	$path:=This:C1470._getenv("HF_HOME")
	If ($path#"")
		return This:C1470._folder($path).folder("hub")
	End if 
	
	$path:=This:C1470._getenv("XDG_CACHE_HOME")
	If ($path#"")
		return This:C1470._folder($path).folder("huggingface/hub")
	End if 
	
	return Folder:C1567(fk home folder:K87:24).folder(".cache/huggingface/hub")
	
Function _folder($path : Text) : 4D:C1709.Folder
	
	//expand ~ like os.path.expanduser
	If ($path="~")
		return Folder:C1567(fk home folder:K87:24)
	End if 
	If (($path="~/@") || ($path="~\\@"))
		return Folder:C1567(fk home folder:K87:24).folder(Replace string:C233(Substring:C12($path; 3); "\\"; "/"; *))
	End if 
	
	If (Is Windows:C1573)
		return Folder:C1567($path; fk platform path:K87:2)
	End if 
	
	return Folder:C1567($path; fk posix path:K87:1)
	
Function _getenv($name : Text) : Text
	
	//environment of the 4D process (inherited by the child process)
	var $worker : 4D:C1709.SystemWorker
	var $value : Text
	
	If (Is Windows:C1573)
		$worker:=4D:C1709.SystemWorker.new("cmd /c echo %"+$name+"%"; {hideWindow: True:C214})
	Else 
		$worker:=4D:C1709.SystemWorker.new("/usr/bin/printenv "+$name)
	End if 
	
	$worker.wait(5)
	$value:=String:C10($worker.response)
	$value:=Replace string:C233(Replace string:C233($value; Line feed:K15:40; ""; *); Carriage return:K15:38; ""; *)
	
	If ($value=("%"+$name+"%"))  //cmd echoes unset variables verbatim
		$value:=""
	End if 
	
	return $value