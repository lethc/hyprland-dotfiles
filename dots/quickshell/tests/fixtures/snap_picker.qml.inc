    property var catalog: [] // Injected from the production JSON by test_snap_picker.py.
    function test_monitor_options_keep_complete_last_and_backend_indices() {
        verify(catalog.length === 8);
        for (const sample of [
            {width:1366,height:768,scale:1,transform:0,count:5},
            {width:1920,height:1080,scale:1,transform:0,count:8},
            {width:2732,height:1536,scale:2,transform:0,count:5},
            {width:1080,height:1920,scale:1,transform:1,count:8},
            {width:768,height:1366,scale:1,transform:0,count:1},
            {width:960,height:500,scale:1,transform:0,count:1}
        ]) {
            const options=Logic.options(catalog,Object.assign({reserved:[0,24,0,0]},sample));
            compare(options.length,sample.count);
            compare(Logic.complete(options),{layout:options.length-1,zone:0});
            const width=(sample.transform%2?sample.height:sample.width)/sample.scale;
            const p=Logic.picker(width,options.length);
            verify(p.x >= 16);
            verify(p.cardWidth >= 80);
            for (let i=0;i<options.length;++i) {
                compare(options[i].zones,catalog[options[i].sourceIndex].zones);
                for (let j=0;j<options[i].zones.length;++j) {
                    const z=options[i].zones[j];
                    const x=p.x+16+i*(p.cardWidth+10)+4+(z[0]+z[2]/2)*(p.cardWidth-8);
                    const y=p.y+34+(z[1]+z[3]/2)*50;
                    compare(Logic.drop(options,width,x,y,true),{layout:i,zone:j});
                }
            }
            const full=Logic.drop(options,width,width/2,0,true);
            compare(options[full.layout].sourceIndex,Logic.complete(catalog).layout);
        }
        compare(catalog[5].name,"Completa"); // Presentation must not reorder the adapter's definitions.
        const reserved=Logic.options(catalog,{width:1920,height:1080,scale:1,transform:0,reserved:[300,24,300,0]});
        compare(reserved.length,5);
        compare(Logic.options(catalog,null).length,1);
    }
