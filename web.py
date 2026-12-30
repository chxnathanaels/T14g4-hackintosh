import sys, time
from selenium import webdriver
b = webdriver.Safari() if sys.argv[1] == 'safari' else webdriver.Chrome()
try:
    b.set_window_size(1400, 1000); b.get('http://localhost:8765/uji-grafis.html'); b.find_element('id', 'go').click()
    for i in range(120):
        time.sleep(2)
        if b.execute_script('return !!window.__rows'): break
    print('\n'.join(': '.join(r) for r in b.execute_script('return rows'))); print(b.find_element('id', 'now').text)
    b.save_screenshot(sys.argv[1] + '.png')
finally: b.quit()
