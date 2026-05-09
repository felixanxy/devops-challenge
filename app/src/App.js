import HtmlEditor from './components/htmlEditor';
import { useCallback, useState } from 'react';
import Console from './components/console';
import defaultCode from './code';

function App() {
  const [code, setCode] = useState(defaultCode);
  const onChange = useCallback((value, viewUpdate) => {
    setCode(value);
  }, []);

  console.log(code);

  return (
    <div className='flex flex-col min-h-[100vh]'>
      <div className='md:h-[100vh] grid grid-cols-1 md:grid-cols-2 flex-1'>
        <div className='min-h-[50vh] max-h-[50vh] md:max-h-full flex flex-wrap gap-1'>
          <HtmlEditor onChange={onChange} code={code} />
          {/* <CssEditor /> */}
          {/* <JsEditor /> */}
        </div>
        <Console code={code} />
      </div>
    </div>
  );
}

export default App;
